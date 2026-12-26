# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The page size of a list" do
  it "goes back to the start of the same list, with every choice in its own shape" do
    create_list(:stock, 2)
    get "/instruments", params: { category: "stock", search: "", kinds: %w[a b], params: { step: "0.03" }, items: 1, page: 2 }

    fields = response.parsed_body.css(".pager-size input[type=hidden]").map { |field| [field["name"], field["value"]] }
    expect(fields).to contain_exactly(%w[category stock], %w[kinds[] a], %w[kinds[] b], %w[params[step] 0.03])
  end
end
