# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationFormBuilder do
  def fields_of(record, &)
    Capybara.string(helper.form_with(model: record, url: "/", builder: described_class, &))
  end

  let(:refused) { PriceAlert.new(price: -3).tap(&:validate) }

  it "writes the reason under the field, ties it to the field and keeps its hint", :aggregate_failures do
    form = fields_of(refused) { |f| f.number_field(:price, class: "form-input", aria: { describedby: "hint", label: "Price" }) }
    price = form.find("input.form-input.is-invalid[aria-invalid=true][aria-label=Price][autofocus]")

    expect(price["aria-describedby"]).to eq("price_alert_price_error hint")
    expect(form.find("input + p.form-error#price_alert_price_error").text).to eq("Choose a price above zero")
  end

  it "finds the reason against a missing record on the field of its id", :aggregate_failures do
    form = fields_of(refused) { |f| f.select(:asset_id, ["AAPL"], {}, class: "form-select") }

    expect(form).to have_css("select.form-select.is-invalid[aria-describedby=price_alert_asset_id_error] option", text: "AAPL")
    expect(form.find("select + p").text).to eq("Choose an asset")
  end

  it "moves the cursor to the first refused field", :aggregate_failures do
    fields = ->(f) { f.text_field(:scale_on, autofocus: true) + f.select(:asset_id, []) + f.number_field(:price, autofocus: true) }

    expect(fields_of(refused, &fields).all("[autofocus]").pluck(:name)).to eq(["price_alert[asset_id]"])
    expect(fields_of(PriceAlert.new, &fields).all("[autofocus]").pluck(:name)).to eq(%w[price_alert[scale_on] price_alert[price]])
  end

  it "leaves the other fields and the labels alone" do
    fields = ->(f) { f.label(:price) + f.text_field(:scale_on, class: "form-input") }

    expect(fields_of(refused, &fields).native.at_css("form").inner_html)
      .to eq(fields_of(PriceAlert.new, &fields).native.at_css("form").inner_html)
  end

  it "draws a password with a button to show it, and the reason under both", :aggregate_failures do
    form = fields_of(User.new(password: "abc").tap(&:validate)) { |f| f.password_field(:password, class: "form-input") }

    expect(form).to have_css(".password-field > input.form-input.is-invalid[type=password][spellcheck=false][autocapitalize=none] + button[type=button]")
    expect(form.find(".password-field + p#user_password_error").text).to eq("Password is too short (minimum 6 characters)")
  end

  it "names the password that a button shows, and keeps the data given to its field" do
    form = fields_of(User.new) { |f| f.password_field(:current_password, data: { kept: "yes" }) }

    expect(form).to have_css("input[data-kept=yes][data-password-field-target=field] + button", text: "current password")
  end

  it "draws the fields of a form without a record" do
    expect(helper.form_with(url: "/", builder: described_class) { |f| f.email_field(:email) + f.select(:sort, ["name"]) })
      .to include('type="email"', "<option").and(satisfy { |html| html.exclude?("form-error") })
  end
end
