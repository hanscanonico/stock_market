# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Feature flags in specs" do
  it "are on until an example switches them off", :aggregate_failures do
    expect(Flipper.enabled?(:example_flag)).to be(true)

    Flipper.disable(:example_flag)
    expect(Flipper.enabled?(:example_flag)).to be(false)
  end

  it "are each switched off by an example too", :aggregate_failures do
    code = Rails.root.glob("{app,lib}/**/*.{rb,erb,rake}").map(&:read).join
    specs = Rails.root.glob("spec/**/*_spec.rb").map(&:read).join
    names = code.scan(/Flipper\.enabled\?\(\s*([^,)\s]+)/).flatten.uniq

    expect(names).to all(start_with(":"))
    expect(names.reject { |name| specs.match?(/Flipper\.disable\(#{Regexp.escape(name)}\b/) }).to be_empty
  end

  it "can cover a share of the actors only", :aggregate_failures do
    Flipper.enable_percentage_of_actors(:example_flag, 0)
    expect(Flipper.enabled?(:example_flag, Flipper::Actor.new("AAPL"))).to be(false)

    Flipper.enable_percentage_of_actors(:example_flag, 100)
    expect(Flipper.enabled?(:example_flag, Flipper::Actor.new("AAPL"))).to be(true)
  end
end
