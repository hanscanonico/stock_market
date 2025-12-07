# frozen_string_literal: true

module DateParsing
  extend ActiveSupport::Concern

  private

  def parse_date(date_string)
    return nil if date_string.blank?

    Date.parse(date_string)
  rescue ArgumentError
    nil
  end
end

