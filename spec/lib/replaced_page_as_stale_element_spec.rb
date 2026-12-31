# frozen_string_literal: true

require "rails_helper"

RSpec.describe ReplacedPageAsStaleElement do
  let(:bridge) do
    Class.new do
      prepend ReplacedPageAsStaleElement

      def execute(message) = raise(Selenium::WebDriver::Error::UnknownError, message)
    end.new
  end

  it "calls an element of a replaced page stale, an error that Capybara tries again" do
    expect { bridge.execute("Node with given id does not belong to the document") }
      .to raise_error(Selenium::WebDriver::Error::StaleElementReferenceError)
  end

  it "leaves any other unknown error as it is" do
    expect { bridge.execute("the browser has crashed") }.to raise_error(Selenium::WebDriver::Error::UnknownError)
  end
end
