# frozen_string_literal: true

# A period that isn't over, with the change of an index up to the close of +as_of+, in %.
PeriodUnderWay = Data.define(:first_day, :last_day, :change, :as_of)
