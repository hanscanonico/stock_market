# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Libraries loaded at their first use" do
  # Read before any example runs. In CI, as in production, the whole app is loaded by then.
  at_the_start = Object.autoload?(:Anthropic)

  it "leave the SDK of Claude to the jobs that call it" do
    expect(at_the_start).to eq("anthropic")
  end

  it "leave most of Stripe and of the time zones unread" do
    expect(Rails.application.config.eager_load_namespaces).not_to include(Stripe, TZInfo)
  end
end
