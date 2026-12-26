# frozen_string_literal: true

# The test environment lets every form through. An example with :forgery_protection checks its token, as production does.
RSpec.configure do |config|
  config.around(:each, :forgery_protection) do |example|
    ActionController::Base.allow_forgery_protection = true
    example.run
  ensure
    ActionController::Base.allow_forgery_protection = false
  end
end
