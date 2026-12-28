# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A page opened from another", :js do
  before { driven_by(:selenium_chrome_headless) }

  # Every text put in the region that screen readers follow, whichever page it is on.
  def listen
    page.execute_script(<<~JS)
      window.heard = []
      new MutationObserver((changes) => {
        for (const { target } of changes) if (target.id === "announcements" && target.textContent) heard.push(target.textContent)
      }).observe(document.documentElement, { childList: true, subtree: true })
    JS
  end

  def heard = page.evaluate_script("window.heard")

  # More than it takes a page to say something.
  def stay = page.evaluate_async_script("setTimeout(arguments[0], 200)")

  def open_from_the_menu(name)
    wait_for_turbo { within("#navbar-links") { click_link name } }
    expect(page).to have_css("#announcements", exact_text: page.title)
  end

  def press(key)
    page.driver.browser.action.send_keys(key).perform
  end

  it "has its title read once, on the way back too", :aggregate_failures do
    visit articles_path
    expect(page).to have_css("#announcements", exact_text: "")
    listen
    open_from_the_menu("Market stats")
    open_from_the_menu("Guides")
    wait_for_turbo { page.go_back }
    expect(page).to have_css("#announcements", exact_text: page.title)

    expect(heard).to match([/Statistics/i, /guides/i, /Statistics/i])
  end

  it "has its title read once after a copy of it" do
    visit articles_path
    open_from_the_menu("Market stats")
    listen
    answers = Queue.new
    refuse_requests { |request| request.path == articles_path && answers.pop && false }
    within("#navbar-links") { click_link "Guides" }
    expect(page).to have_css("html[data-turbo-preview] h1", text: "Investing guides")
    stay
    wait_for_turbo { 2.times { answers.push(:now) } }

    expect(page).to have_css("#announcements", exact_text: page.title)
    expect(heard).to eq([page.title])
  end

  it "has only the title of the page one stops at read", :aggregate_failures do
    visit articles_path
    open_from_the_menu("Market stats")
    open_from_the_menu("What-if calculator")
    page.execute_script("history.back(); setTimeout(() => history.back(), 40)")

    expect(page).to have_css("h1", text: "Investing guides")
    expect(page).to have_css("#announcements", exact_text: page.title)
  end

  it "keeps quiet on the way back from one of its own links" do
    visit articles_path
    listen
    click_link "Investing strategies"
    expect(page).to have_current_path(/#/, url: true)
    wait_for_turbo { page.go_back }
    stay
    open_from_the_menu("Market stats")

    expect(heard).to eq([page.title])
  end

  it "keeps quiet as it brings itself up to date" do
    visit articles_path
    listen
    wait_for_turbo { page.execute_script(<<~JS) }
      document.head.insertAdjacentHTML("beforeend", '<meta name="turbo-refresh-method" content="morph">')
      Turbo.visit(location.href, { action: "replace" })
    JS
    stay
    open_from_the_menu("Market stats")

    expect(heard).to eq([page.title])
  end

  it "has the result of a form read with its title", :aggregate_failures do
    login_as(create(:user), scope: :user)
    visit articles_path
    listen
    find(".navbar-dropdown-trigger").click
    wait_for_turbo { click_button "Sign out" }

    expect(page).to have_css("#announcements", exact_text: "You are signed out in every browser. #{page.title}")
    expect(heard.size).to eq(1)
  end

  it "lets the keyboard skip the header", :aggregate_failures do
    visit articles_path
    open_from_the_menu("Market stats")
    expect(page).to have_no_css(".skip-link")

    press(:tab)
    expect(page).to have_css(".skip-link:focus", text: "Skip to content")
    press(:enter)
    press(:tab)
    expect(page).to have_css("main a:focus, main button:focus")
  end
end
