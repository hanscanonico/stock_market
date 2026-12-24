# frozen_string_literal: true

module Arena
  # Whether +models+ strategies did better with what they all bought on the same day than with what one bought alone,
  # from the rows of PurchaseAgreementService.
  class PurchaseAgreement
    ENOUGH_CASES = 20

    attr_reader :rows, :models

    def initialize(rows, models:)
      @rows = rows
      @models = models
    end

    def alone = row(1)
    def together = row(models)

    def comparable? = [alone, together].all? { |row| row && row.cases >= ENOUGH_CASES }

    # Two standard errors of the gap between two shares, as if the cases were independent.
    def within_chance?
      share = (alone.beat + together.beat).fdiv(alone.cases + together.cases)
      error = Math.sqrt(share * (1 - share) * (1.fdiv(alone.cases) + 1.fdiv(together.cases)))
      (alone.beat_pct - together.beat_pct).abs <= 200 * error
    end

    private

    def row(count) = rows.find { |row| row.models == count }
  end
end
