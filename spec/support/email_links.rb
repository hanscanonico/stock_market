# frozen_string_literal: true

module EmailLinks
  def visit_link_of_last_email
    link = Capybara.string(ActionMailer::Base.deliveries.last.body.decoded).find("a[href*='token']")[:href]
    visit URI(link).request_uri
  end
end

RSpec.configure do |config|
  config.include EmailLinks, type: :system
end
