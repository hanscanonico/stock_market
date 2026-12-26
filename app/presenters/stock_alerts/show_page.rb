# frozen_string_literal: true

module StockAlerts
  class ShowPage
    SYMBOLS_SHOWN = 12

    Example = Data.define(:key, :article, :condition, :prefill, :matches) do
      def total = matches.size
      def shown = matches.first(SYMBOLS_SHOWN)
      def hidden_count = total - shown.size
      def screen = Screeners::ReadyScreen::ALL.find { |ready| key == :"rsi_#{ready.key}" }
    end

    def self.build
      new
    end

    delegate :session_date, to: :result

    def examples
      @examples ||= Indicators::AlertExample::ALL.map do |example|
        Example.new(key: example.key, article: example.article, condition: example.condition,
                    prefill: example.params,
                    matches: result.matches.fetch(example.key, []))
      end
    end

    def price_example = @price_example ||= PriceAlerts::Example.build

    # The email the first example would have sent: nil on a day that set none off.
    def sample_email
      return @sample_email if defined?(@sample_email)

      fired = examples.find { |example| example.matches.any? }
      asset = fired && Asset.find_by_symbol(fired.matches.first.symbol)
      @sample_email = asset && IndicatorAlerts::FiredEmail.build(alerts: [sample_alert(fired, asset)])
    end

    def free_alerts = Entitlement::FREE_ACTIVE_ALERTS

    # { group => [IndicatorConfig] }
    def indicators_by_group = indicators.group_by(&:group)

    def indicator_count = indicators.size

    private

    def sample_alert(example, asset)
      IndicatorAlert.new(**example.prefill, asset: asset, last_triggered_bar_on: session_date)
    end

    def indicators = IndicatorConfig::REGISTRY.values

    def result
      @result ||= Indicators::AlertExamplesService.call
    end
  end
end
