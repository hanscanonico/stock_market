# frozen_string_literal: true

module EmailLinks
  def visit_link_of_last_email(to: "token")
    mail = ActionMailer::Base.deliveries.last
    link = Capybara.string((mail.html_part || mail).body.decoded).find("a[href*='#{to}']")[:href]
    visit URI(link).request_uri
  end
end

RSpec.configure do |config|
  config.include EmailLinks, type: :system
end
