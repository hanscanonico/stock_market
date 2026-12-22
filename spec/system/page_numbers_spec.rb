# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Page numbers", :js do
  let(:unusable) { ["[role='separator']", "[aria-label='Previous']"] }

  def look(selector)
    page.evaluate_script(<<~JS)
      (({ backgroundColor, pointerEvents }) => [backgroundColor, pointerEvents])(
        getComputedStyle(document.querySelector(".pagy #{selector}"))
      )
    JS
  end

  shared_examples "a pager that shows where you are" do
    it "sets the current page, the dots and a dead arrow apart from the links", :aggregate_failures do
      expect(page).to have_css(".pagy [aria-current='page']", text: "1", exact_text: true)

      link = look("a[href]")
      current = look("[aria-current='page']")
      expect([link, current].map(&:last)).to eq(%w[auto none])
      expect(current.first).not_to eq(link.first)
      expect(unusable.map { |item| look(item) }.uniq).to eq([["rgba(0, 0, 0, 0)", "none"]])
    end
  end

  context "with a public list" do
    before do
      Array.new(10) { |i| create(:stock, symbol: "STK#{i}") }
      visit instruments_path(items: 1)
    end

    it_behaves_like "a pager that shows where you are"
  end

  context "with an admin list" do
    before do
      create_list(:user, 10)
      login_as(create(:user, role: "admin"), scope: :user)
      visit admin_users_path(items: 1)
    end

    it_behaves_like "a pager that shows where you are"
  end
end
