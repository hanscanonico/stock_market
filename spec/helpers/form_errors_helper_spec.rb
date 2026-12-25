# frozen_string_literal: true

require "rails_helper"

RSpec.describe FormErrorsHelper do
  let(:alert) { PriceAlert.new(price: -3, user: User.new) }

  before { helper.default_form_builder = ApplicationFormBuilder }

  def form(&fields)
    fields ||= ->(f) { f.number_field(:price) }
    Capybara.string(helper.form_with_errors(model: alert, url: "/", class: "alert-form", &fields))
  end

  def place_kept? = helper.content_for(:head).to_s.include?('content="preserve"')

  it "says above the form what no field of it says", :aggregate_failures do
    alert.validate
    alert.errors.add(:base, "Two reasons more")

    expect(form.all(".alert-error[role=alert] p").map(&:text)).to eq(["Choose an asset", "Two reasons more"])
    expect(form).to have_css(".alert-error + form.alert-form .form-error", text: "Choose a price above zero", count: 1)
    expect(place_kept?).to be(false)
  end

  it "keeps the page at the field once the fields say it all", :aggregate_failures do
    alert.validate

    expect(form { |f| f.select(:asset_id, []) + f.number_field(:price) }).to have_css(".form-error", count: 2).and have_no_css("[role=alert]")
    expect(place_kept?).to be(true)
  end

  it "adds nothing to a form that nobody refused", :aggregate_failures do
    expect(form).to have_css("form.alert-form input").and have_no_css("[role=alert], .form-error")
    expect(place_kept?).to be(false)
  end
end
