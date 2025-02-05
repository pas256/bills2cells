# frozen_string_literal: true

require 'cli/ui'
require 'active_support/all'

# A collection of date utility methods.
module DateUtils
  # Suggests start and end dates and allow the user to confirm them.
  #
  # @return [Array<Date>] An array containing the confirmed start and end dates.
  def self.start_and_end_dates
    today = Date.today
    suggested_start_date = suggest_start_date(today)
    start_date = confirm_start_date(suggested_start_date)
    suggested_end_date = suggest_end_date(today)
    end_date = confirm_end_date(suggested_end_date, start_date)
    print_confirmation(start_date, end_date)
    [start_date, end_date]
  end

  # Formats a given date to a string in the format 'YYYY-MM'.
  #
  # @param [Date] some_date The date to be formatted.
  # @return [String] The formatted date string.
  def self.display_date(some_date)
    some_date.strftime('%Y-%m')
  end

  # Number of months between the start and end date.
  #
  # @param [Date] start_date The start date.
  # @param [Date] end_date The end date.
  # @return [Integer] The number of months between the start and end dates.
  def self.months_between(start_date, end_date)
    ((end_date.year * 12) + end_date.month) - ((start_date.year * 12) + start_date.month) + 1
  end

  # Suggests a start date based on the given date.
  #
  # If the given date is in January, February, or March, the start date will be January 1st of the previous year.
  # Otherwise, the start date will be the beginning of the same month in the previous year.
  #
  # @param today [Date] The current date.
  # @return [Date] The suggested start date.
  def self.suggest_start_date(today)
    today.month <= 3 ? Date.parse("#{today.year - 1}-01-01") : today.prev_month(12).beginning_of_month
  end

  # Suggests the end date for a billing period.
  #
  # This method calculates the end date by taking the beginning of the current month
  # and subtracting one day. This effectively gives the last day of the previous month.
  #
  # @param today [Date] The current date.
  # @return [Date] The suggested end date, which is the last day of the previous month.
  def self.suggest_end_date(today)
    today.beginning_of_month - 1.day
  end

  # Confirms and parses the start date for fetching data.
  #
  # This method prompts the user to enter a start date, with a default value
  # suggested by the `suggested_start_date` parameter. The entered date is then
  # parsed and returned as a Date object representing the first day of the month.
  #
  # @param suggested_start_date [Date] the default start date suggested to the user
  # @return [Date] the confirmed start date as a Date object representing the first day of the month
  # @raise [ArgumentError] if the entered date is invalid
  def self.confirm_start_date(suggested_start_date)
    start_date_entered = get_date(
      default: display_date(suggested_start_date), description: 'Fetch data starting from'
    )
    Date.parse("#{start_date_entered}-01")
  end

  # Confirms and returns the end date for fetching data.
  #
  # This method prompts the user to confirm or enter an end date for fetching data,
  # based on a suggested end date and a start date. It then parses and returns the
  # confirmed end date.
  #
  # @param suggested_end_date [Date] The suggested end date for fetching data.
  # @param start_date [Date] The start date for fetching data.
  # @return [Date] The confirmed end date, with the day set to the first of the month.
  # @raise [ArgumentError] If the entered date is invalid.
  def self.confirm_end_date(suggested_end_date, start_date)
    end_date_entered = get_date(
      default: display_date(suggested_end_date),
      description: 'Fetch data until',
      last_months: months_between(start_date, suggested_end_date),
      from_start: start_date
    )
    end_date_only_part = end_date_entered.split(' ').first
    Date.parse("#{end_date_only_part}-01")
  end

  # Generates a list of date options for the last specified number of months and prompts the user to select one.
  #
  # @param default [String] the default option to be selected
  # @param description [String] the description for the prompt (default: 'Fetch data starting from')
  # @param last_months [Integer] the number of months to generate options for (default: 18)
  # @param from_start [Date, nil] the start date to calculate the number of months from (default: nil)
  # @return [String] the selected date option
  def self.get_date(default:, description: 'Fetch data starting from', last_months: 18, from_start: nil)
    # Generate options for the last 18 months
    last_months = 0 if last_months.negative?
    options = (0..last_months).filter_map do |i|
      d = Date.today - i.months
      opt = d.strftime('%Y-%m')
      if from_start
        # Append the number of months from the start date to the option
        mb = months_between(from_start, d)
        opt += " (#{mb} #{'month'.pluralize(mb)} of data)"
      end
      opt
    end
    # First the first option that starts with the default value
    default_opt = options.find { |opt| opt.start_with?(default) }
    CLI::UI.ask(description, options: options, default: default_opt)
  end

  # Prints a confirmation message indicating the date range and the number of months between the start and end dates.
  #
  # @param start_date [Date] the start date of the range
  # @param end_date [Date] the end date of the range
  def self.print_confirmation(start_date, end_date)
    num_of_months = months_between(start_date, end_date)
    puts "Fetching data from #{start_date.strftime('%Y-%m')} to #{end_date.strftime('%Y-%m')} (#{num_of_months} months total)..."
  end
end
