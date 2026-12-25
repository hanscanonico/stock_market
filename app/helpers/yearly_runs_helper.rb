# frozen_string_literal: true

module YearlyRunsHelper
  def live_yearly_runs_attributes(page)
    page.now ? live_quotes_attributes("live_yearly_runs", live_yearly_runs_path) : {}
  end

  def yearly_runs_sequel(sequel)
    t("yearly_runs.sequel.text", from: sequel.first_year, run: Assets::YearlyRunsService::LONG,
                                 after: article_percent(sequel.after_a_run, signed: false, precision: 0),
                                 usual: article_percent(sequel.usual, signed: false, precision: 0))
  end
end
