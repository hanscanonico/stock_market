# frozen_string_literal: true

module QueryCounting
  def count_queries(&)
    count = 0
    counter = ->(_name, _start, _finish, _id, payload) { count += 1 unless payload[:name] == "SCHEMA" }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &)
    count
  end

  def count_rows(&)
    rows = 0
    counter = ->(*, payload) { rows += payload[:row_count].to_i unless payload[:name] == "SCHEMA" }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &)
    rows
  end
end

RSpec.configure { |config| config.include QueryCounting }
