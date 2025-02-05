# frozen_string_literal: true

require 'aws-sdk-sts'
require 'aws-sdk-organizations'

# Module for dealing with AWS credentials
module Credentials
  class << self
    def whoami
      sts = Aws::STS::Client.new
      response = sts.get_caller_identity
      response.to_h
    end

    def account_name
      org = Aws::Organizations::Client.new
      account_id = whoami[:account]
      account = org.describe_account(account_id: account_id).account
      account.name
    end

    def aws_account_details
      cred = whoami
      account_id = cred[:account]
      aws_account_name = account_name

      puts CLI::UI.fmt "AWS Account:   {{blue:#{aws_account_name} (#{account_id})}}"
      puts CLI::UI.fmt "Accessing via: {{blue:#{cred[:arn]}}}"

      [account_id, aws_account_name]
    rescue Aws::STS::Errors::ExpiredToken, Aws::Errors::MissingRegionError => e
      puts "Error: #{e.message}"
      puts "Call 'assume -t' to refresh the token and try again"
      exit 1
    end

    def confirm_access
      begin
        account_id, aws_account_name = aws_account_details
        exit 1 unless CLI::UI::Prompt.confirm('Fetch billing data for this account?', default: false)
      rescue Interrupt
        exit 1
      end

      [account_id, aws_account_name]
    end
  end
end

# # Set AWS region and credentials
# Aws.config.update(region: 'us-east-1')

# # creds = Aws::SharedCredentials.new(profile_name: 'infra')
# sso_credentials = Aws::SSOCredentials.new(
#   sso_account_id: '350813028595',
#   sso_role_name: 'AWSAdministratorAccess',
#   sso_region: 'us-west-2',
#   sso_session: 'hustle'
# )
