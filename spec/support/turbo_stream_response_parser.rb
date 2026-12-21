# frozen_string_literal: true

# Runs after turbo-rails' own hook, which installs TurboStreamEncoder without a response parser.
ActiveSupport.on_load(:action_dispatch_integration_test) do
  ActionDispatch::RequestEncoder::TurboStreamEncoder.define_method(:response_parser) { ->(body) { Nokogiri::HTML(body) } }
end
