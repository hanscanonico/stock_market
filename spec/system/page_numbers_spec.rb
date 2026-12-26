# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Page numbers", :js do
  after { clear_emulated_width }

  def background(selector)
    page.evaluate_script("getComputedStyle(document.querySelector('.pager #{selector}')).backgroundColor")
  end

  def left_of(link) = link.native.rect.x

  def pager_height = page.evaluate_script("document.querySelector('.pager').offsetHeight")

  shared_examples "a pager that shows where you are" do
    it "sets the current page apart, and leads to the others from the same places", :aggregate_failures do
      expect(page).to have_css(".pager [aria-current='page']", text: "1", exact_text: true)
      expect(background("[aria-current]")).not_to eq(background("a[href].pager-number"))
      expect(page).to have_no_link("Previous").and have_css("a[aria-disabled='true']", text: "Previous")
      before = left_of(find_link("Next"))

      click_link "Next"
      expect(page).to have_css(".pager [aria-current='page']", text: "2", exact_text: true).and have_link("Previous")
      expect(left_of(find_link("Next"))).to eq(before)
      expect(page).to have_current_path(/page=2/)
    end

    it "says on a phone which page it is, in one row", :aggregate_failures do
      emulate_width(360)

      expect(page).to have_css(".pager", text: "Previous Page 1 of 10 Next", normalize_ws: true)
      expect(pager_height).to be < 50
    end
  end

  context "with a public list" do
    before do
      Array.new(10) { |i| create(:stock, symbol: "STK#{i}") }
      visit instruments_path(items: 1)
    end

    let(:left_of_the_menu) { "document.querySelector('.pager-size').getBoundingClientRect().left" }

    it_behaves_like "a pager that shows where you are"

    it "stays in one row on the smallest phone in French" do
      emulate_width(320)
      visit "/fr/instruments?items=1&page=10"

      expect(page).to have_css(".pager", text: "Précédent Page 10 sur 10 Suivant", normalize_ws: true)
      expect(pager_height).to be < 50
    end

    it "shows as many rows as chosen, and says how many", :aggregate_failures do
      expect(page).to have_select("Per page", selected: "1", options: %w[1 25 50 100])
      visit instruments_path(items: 1, search: "STK")
      select "25", from: "Per page"

      expect(page).to have_css("tbody tr", count: 10)
      expect(page).to have_current_path("/instruments?search=STK&items=25")
    end

    it "keeps the choice of a size where it was once the list is on one page" do
      2.times { create_list(:stock, 8) }
      visit instruments_path(items: 25)
      place = page.evaluate_script(left_of_the_menu)
      select "50", from: "Per page"

      expect(page).to have_css("tbody tr", count: 26).and have_no_css(".pager")
      expect(page.evaluate_script(left_of_the_menu)).to be_within(1).of(place)
    end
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
