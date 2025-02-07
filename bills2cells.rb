#!/usr/bin/env ruby

# frozen_string_literal: true

require 'aws-sdk-costexplorer'
require 'aws-sdk-organizations'
require 'json'
require 'csv'
require 'date'
require 'cli/ui'
require 'byebug'
require 'active_support/all'

require './lib/mappings'
require './lib/credentials'
require './lib/date_utils'
require './lib/orgs'

def service_costs_to_bill(main_costs)
  main_costs.results_by_time.each do |result|
    time_period = result.time_period
    start_date = time_period[:start]
    @periods << start_date unless @periods.include?(start_date)

    result.groups.each do |group|
      linked_account = group[:keys][0].strip
      service_name = group[:keys][1].strip
      cost = group[:metrics]['NetUnblendedCost'][:amount].to_f.round(4)

      @bill[linked_account] ||= {}

      next if service_name == 'EC2 - Other'

      service = service_map[service_name] || service_name
      @bill[linked_account][service] ||= {}

      @bill[linked_account][service][start_date] = (@bill[linked_account][service][start_date] || 0) + cost
    end
  end
end

def ec2_other_costs_to_bill(ec2_other_costs)
  ec2_other_costs.results_by_time.each do |result|
    time_period = result.time_period
    start_date = time_period[:start]

    result.groups.each do |group|
      linked_account = group[:keys][0]
      operation = group[:keys][1]

      cost = group[:metrics]['NetUnblendedCost'][:amount].to_f.round(4)

      service = ec2_other_api_operation_map[operation] || "EC2 - Other: #{operation}"
      @bill[linked_account][service] ||= {}
      @bill[linked_account][service][start_date] = (@bill[linked_account][service][start_date] || 0) + cost
    end
  end
end

account_id, account_name = Credentials.aws_account_details
inclusive_start_date, inclusive_end_date = DateUtils.start_and_end_dates

puts 'Fetching Account and Organization details...'
accounts = Orgs.accounts
# puts accounts

@bill = {}
@periods = []

# Convert inclusive dates to exclusive ones for the CUR query
str_start_date = inclusive_start_date.strftime('%Y-%m-%d')
exclusive_end_date = Date.parse(inclusive_end_date.strftime('%Y-%m-01')).next_month
str_end_date = exclusive_end_date.strftime('%Y-%m-%d')

# Get the bulk of the data from Cost Explorer API
puts "Fetching CUR from #{str_start_date} to #{str_end_date}..."
client = Aws::CostExplorer::Client.new
next_page_token = nil

query = {
  time_period: {
    start: str_start_date,
    end: str_end_date
  },
  granularity: 'MONTHLY',
  metrics: ['NetUnblendedCost'],
  group_by: [
    {
      type: 'DIMENSION',
      key: 'LINKED_ACCOUNT'
    },
    {
      type: 'DIMENSION',
      key: 'SERVICE'
    }
  ]
}
loop do
  main_costs = client.get_cost_and_usage(query)
  service_costs_to_bill(main_costs)
  next_page_token = main_costs[:next_page_token]
  query[:next_page_token] = next_page_token
  break if next_page_token.nil?
rescue Aws::CostExplorer::Errors::ServiceError => e
  puts "Error fetching cost data: #{e.message}"
  exit 1
end

# Modify the query to break down EC2-Other costs by Operation
query[:filter] = {
  dimensions: {
    key: 'SERVICE',
    values: ['EC2 - Other']
  }
}
query[:group_by] = [
  {
    type: 'DIMENSION',
    key: 'LINKED_ACCOUNT'
  },
  {
    type: 'DIMENSION',
    key: 'OPERATION'
  }
]
query.delete(:next_page_token)

puts 'Fetching API data for EC2-Other...'
loop do
  ec2_other_costs = client.get_cost_and_usage(query)
  ec2_other_costs_to_bill(ec2_other_costs)
  next_page_token = ec2_other_costs[:next_page_token]
  query[:next_page_token] = next_page_token
  break if next_page_token.nil?
end

puts 'Processing data...'

# puts bill.to_json

# Convert data to CSV format
csv_data = CSV.generate(col_sep: "\t") do |csv|
  # Write header row
  header_row = [
    'Account', 'Account ID', 'Account Name', 'Account Email', 'Account Status',
    'OU Name', 'OU ID',
    'Service'
  ]
  # Add months to header row
  header_row += @periods.sort.map { |date| DateUtils.display_date(Date.parse(date)) }
  csv << header_row

  # Write data rows
  accounts.each do |id, account|
    next if @bill[id].nil?

    services = @bill[id].keys.sort_by(&:downcase)
    services.each do |service|
      costs = @periods.map do |month|
        @bill[id][service][month]&.round(2)
      end
      csv << [
        account[:account], account[:id], account[:name], account[:email], account[:status],
        account[:org_unit_name], account[:org_unit_id],
        service,
        *costs
      ]
    end
  end
end

# Output CSV to file
filename = "billing_#{account_id}_#{str_start_date}.csv"
File.write(filename, csv_data)
puts "Wrote data to #{filename}"
