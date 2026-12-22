# frozen_string_literal: true

# For a background request nothing on the page confirms: retries the block within Capybara's wait time.
module Eventually
  def eventually(matcher)
    page.document.synchronize { matcher.clone.matches?(yield) || raise(Capybara::ExpectationNotMet) }
  rescue Capybara::ExpectationNotMet
    expect(yield).to matcher
  end
end

RSpec.configure do |config|
  config.include Eventually, type: :system
end
