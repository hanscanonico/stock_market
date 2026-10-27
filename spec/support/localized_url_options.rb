# frozen_string_literal: true

# Feature specs include url_helpers with their own empty default_url_options; see LocalizedPath.url_options.
module LocalizedUrlOptions
  def url_options
    super.merge(LocalizedPath.url_options)
  end
end

RSpec.configure do |config|
  config.include LocalizedUrlOptions, type: :feature
end
