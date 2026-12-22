# frozen_string_literal: true

# Without this, a failed request shows the debug page, which quotes the spec's own source and so matches any text.
RSpec.shared_context "with the error pages visitors see" do
  before do
    allow(Rails.application).to receive(:env_config).and_wrap_original do |config|
      config.call.merge("action_dispatch.show_detailed_exceptions" => false)
    end
  end
end
