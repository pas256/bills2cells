# frozen_string_literal: true

require 'aws-sdk-organizations'

# Module to interact with AWS Organizations
module Orgs
  def self.org
    @org ||= Aws::Organizations::Client.new # rubocop:disable ThreadSafety/ClassInstanceVariable
  end

  def self.aws_account_details
    org = Aws::Organizations::Client.new

    account_map = {}
    org.list_accounts.each do |response|
      response.accounts.each do |account|
        account_map[account.id] = {
          account: "#{account.name} (#{account.id})",
          id: account.id,
          name: account.name,
          email: account.email,
          status: account.status
        }
      end
    end

    account_map
  end

  def self.accounts
    root_id, = root
    account_map = aws_account_details

    # Call the function with the root_id
    list_org_units_and_accounts(account_map, root_id)
  end

  def self.root
    # List roots OU
    num_roots = 0
    root_id = nil
    root_name = nil
    org.list_roots.each do |response|
      response.roots.each do |root|
        # puts "#{root.id} - #{root.name}"
        root_id = root.id
        root_name = root.name
        num_roots += 1
      end
    end

    if num_roots.zero?
      puts 'Error: No roots found in the organization'
      exit 1
    elsif num_roots > 1
      puts 'Error: More than one root found, which is not a case this code can handle'
      exit 1
    end

    [root_id, root_name]
  end

  # Print out the list of organizational units in the organization
  def self.list_org_units_and_accounts(account_map, parent_id, name = nil, level = 0) # rubocop:disable Metrics/AbcSize
    org_and_account_map = account_map # .dup
    org.list_organizational_units_for_parent(parent_id: parent_id).each do |response|
      response.organizational_units.each do |ou|
        # puts "#{'  ' * level}#{ou.id} - #{ou.name}"
        deep_name = name ? "#{name}/#{ou.name}" : ou.name
        org_and_account_map.merge!(list_org_units_and_accounts(account_map, ou.id, deep_name, level + 1))
      end
    end

    org.list_accounts_for_parent(parent_id: parent_id).each do |response|
      response.accounts.each do |account|
        org_and_account_map[account.id] = account_map[account.id].merge(
          org_unit_id: parent_id,
          org_unit_name: name
        )
        # puts "#{'  ' * level}#{account.id} - #{account.name} - #{account.email} - #{account.status}"
      end
    end

    org_and_account_map
  end
end
