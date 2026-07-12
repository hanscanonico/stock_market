# frozen_string_literal: true

FactoryBot.define do
  factory :indicator_snapshot do
    association :asset, factory: :stock
    date { Date.current }
    kind { "sma" }
    period { 5 }
    params_digest { "" }
    output { "value" }
    spec_key { [kind, period, params_digest, output].join("|") }
    value { 100.12345678 }
  end
end
