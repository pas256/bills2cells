# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DateUtils do
  describe '#display_date' do
    it 'formats the date correctly' do
      date = Date.new(2023, 5, 15)
      expect(DateUtils.display_date(date)).to eq('2023-05')
    end
  end

  describe '#suggest_start_date' do
    it 'suggests the correct start date for dates in January, February, or March' do
      today = Date.new(2023, 2, 15)
      expect(DateUtils.suggest_start_date(today)).to eq(Date.new(2022, 1, 1))
    end

    it 'suggests the correct start date for dates after March' do
      today = Date.new(2023, 5, 15)
      expect(DateUtils.suggest_start_date(today)).to eq(Date.new(2022, 5, 1))
    end
  end

  describe '#suggest_end_date' do
    it 'suggests the correct end date' do
      today = Date.new(2023, 5, 15)
      expect(DateUtils.suggest_end_date(today)).to eq(Date.new(2023, 4, 30))
    end
  end

  describe '#months_between' do
    it 'calculates the number of months between two dates inclusively' do
      start_date = Date.new(2024, 1, 1)
      end_date = Date.new(2024, 12, 2)
      expect(DateUtils.months_between(start_date, end_date)).to eq(12)
    end
  end
end
