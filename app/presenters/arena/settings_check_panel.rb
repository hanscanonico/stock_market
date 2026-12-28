# frozen_string_literal: true

module Arena
  # The part of a test's page about moving the numbers of its rules. Others see it only once there is a result.
  class SettingsCheckPanel
    def self.build(backtest:, owner:, ability:)
      panel = new(backtest: backtest, ability: ability)
      panel if backtest.status_succeeded? && (panel.test || (owner && panel.versions_count.positive?))
    end

    def initialize(backtest:, ability:)
      @backtest = backtest
      @ability = ability
    end

    def state
      if test then :done
      elsif check&.in_progress? then :running
      elsif check&.nothing_to_compare? then :nothing
      elsif !SettingsCheck.fits?(@backtest) then :too_long
      else :offered
      end
    end

    def running? = state == :running
    def allowed? = @ability.can?(:check_settings, @backtest)
    # It stopped on an error, or with the server.
    def interrupted? = state == :offered && check.present?

    def test
      return @test if defined?(@test)

      @test = check&.test
    end

    delegate :token, to: :@backtest
    delegate :longest_wait, to: :check
    def versions_count = @versions_count ||= SettingsCheck.versions_of(@backtest).size
    def done_count = check.runs.size

    private

    def check = @backtest.settings_check
  end
end
