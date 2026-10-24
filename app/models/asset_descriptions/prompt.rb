# frozen_string_literal: true

module AssetDescriptions
  # The instructions sent to the model for one asset in one locale. The system
  # prompt is identical for every request so it stays prompt-cache friendly;
  # everything asset-specific goes in the user message.
  class Prompt
    SYSTEM = <<~PROMPT.squish
      You write short reference descriptions of financial instruments for a public market-data website.
      Write plain prose only: two or three short paragraphs separated by a blank line, about 120 to 200 words
      in total, with no markdown, headings, bullet points or lists.
      Explain what the instrument is, its sector or role in the market, and the factors that typically drive
      its price.
      Never mention current or recent prices, market capitalisation, revenue, earnings or any other figure
      that goes out of date, and never mention recent news or dates.
      Never make predictions and never give investment advice or buy, sell or hold recommendations.
      If you are not confident what this specific instrument is, stay general about its category instead of
      inventing details.
      Write in the language requested in the message, naturally and idiomatically.
      Reply with the description only.
    PROMPT

    LANGUAGES = { "en" => "English", "fr" => "French" }.freeze

    attr_reader :asset, :locale

    def initialize(asset:, locale:)
      @asset = asset
      @locale = locale.to_s
    end

    def user_message
      <<~MESSAGE
        Language: #{LANGUAGES.fetch(locale)}
        Name: #{asset.name}
        Symbol: #{asset.symbol}
        Category: #{asset.category.humanize(capitalize: false)}
        Currency: #{asset.currency_or_usd}
      MESSAGE
    end
  end
end
