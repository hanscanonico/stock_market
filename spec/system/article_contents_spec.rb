# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Links to a section of the same page", :js do
  before { accept_cookie_consent }

  def scroll_position = page.evaluate_script("Math.round(window.scrollY)")

  def open_at(path, scroll)
    visit path
    page.execute_script("document.body.dataset.kept = 'yes'; window.scrollTo({ top: #{scroll}, behavior: 'instant' })")
    wait_for_scroll_to(scroll)
  end

  def wait_for_scroll_to(expected)
    page.document.synchronize do
      raise Capybara::ExpectationNotMet, "at #{scroll_position}, not #{expected}" unless scroll_position == expected
    end
  end

  def follow(link)
    anchor = link[:href].split("#").last
    target = page.evaluate_script(<<~JS)
      (() => {
        const section = document.getElementById("#{anchor}")
        const margin = parseFloat(getComputedStyle(section).scrollMarginTop)
        const lowest = document.documentElement.scrollHeight - window.innerHeight
        return Math.round(Math.min(window.scrollY + section.getBoundingClientRect().top - margin, lowest))
      })()
    JS
    link.click
    wait_for_scroll_to(target)
    expect(page).to have_current_path(/##{anchor}\z/, url: true)
  end

  it "moves within a guide without loading it again, and Back returns to the contents", :aggregate_failures do
    open_at("/articles/what-is-an-etf", 300)
    follow(all(".article-toc a")[2])
    expect(page).to have_css("body[data-kept=yes]")

    page.go_back
    wait_for_scroll_to(300)
    expect(page).to have_current_path(%r{/articles/what-is-an-etf\z}, url: true)
  end

  context "with a screen of a given width" do
    # Selenium reuses one browser across examples, so neither the viewport nor the size must leak.
    after do
      clear_emulated_width
      choose_text_size(16)
    end

    def edges(selector) = page.evaluate_script("document.querySelector('#{selector}').getBoundingClientRect().toJSON()")

    def mark(link) = link.evaluate_script("getComputedStyle(this).borderLeftColor")

    it "keeps the contents of a guide beside its text, and marks the section being read", :aggregate_failures do
      emulate_width(1180)
      open_at("/articles/what-is-an-etf", 0)
      expect(edges(".on-this-page-box")).to include("left" => be >= 16, "right" => be < edges("article")["left"])

      first, _, third = all(".article-toc a").to_a
      follow(third)
      expect(page).to have_css(".article-toc a:target-current", exact_text: third.text, count: 1)
      expect(mark(third)).not_to eq(mark(first))
      expect(edges(".on-this-page-box")["top"]).to be_between(edges(".navbar-bar")["bottom"], 100)
    end

    it "leaves room for them beside a text in small letters" do
      choose_text_size(12)
      emulate_width(885)
      visit "/articles/what-is-an-etf"

      expect(edges(".on-this-page-box")).to include("left" => be >= 12, "right" => be < edges("article")["left"])
    end

    it "lists the sections of a page of statistics above them on a phone, beside them on a wide screen", :aggregate_failures do
      { 320 => be_positive, 1180 => be_negative }.each do |width, right_of_the_text|
        emulate_width(width)
        open_at("/market-dates", 0)
        links = all(".on-this-page-list a").to_a

        expect(links.map(&:text)).to eq(all("main h2[id]").map(&:text)).and have_attributes(size: 3)
        expect(edges(".on-this-page-box")["right"] - edges("h1")["left"]).to right_of_the_text
        expect(page_overflow).to eq(0)
        follow(links.last)
        expect(page).to have_css("body[data-kept=yes]")
      end
    end

    it "puts them before the text where the margin is too narrow", :aggregate_failures do
      emulate_width(1179)
      open_at("/articles/what-is-an-etf", 300)

      expect(edges(".article-toc")["bottom"]).to be <= edges(".article-toc + *")["top"]
      follow(all(".article-toc a")[2])
    end
  end

  it "moves to a topic without loading the list of guides again", :aggregate_failures do
    open_at("/articles", 0)
    follow(all(".contents-topic").last)

    expect(page).to have_css("body[data-kept=yes]")
  end
end
