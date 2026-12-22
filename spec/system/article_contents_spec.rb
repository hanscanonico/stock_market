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

  # The page glides (html scroll-behavior), so its position counts once it has stopped there.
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
    open_at("/articles/what-is-an-etf", 200)
    follow(all(".article-toc-list a")[2])
    expect(page).to have_css("body[data-kept=yes]")

    page.go_back
    wait_for_scroll_to(200)
    expect(page).to have_current_path(%r{/articles/what-is-an-etf\z}, url: true)
  end

  it "moves to a topic without loading the list of guides again", :aggregate_failures do
    open_at("/articles", 0)
    follow(all(".articles-topic").last)

    expect(page).to have_css("body[data-kept=yes]")
  end
end
