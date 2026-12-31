# frozen_string_literal: true

module WallStreetForecastsHelper
  def wall_street_level(level) = article_number(level, precision: 0)
  def wall_street_points(value) = article_number(value, precision: 1)

  def wall_street_source_link(source, text = nil)
    text ||= t("wall_street_forecasts.sources.link", publisher: source.publisher,
                                                     date: l(source.published_on, format: :session))
    link_to(text, source.url, target: "_blank", rel: "noopener")
  end

  def wall_street_revision_link(target)
    revision = target.revision
    text = t("wall_street_forecasts.outlook.#{target.lowered? ? 'lowered' : 'raised'}",
             level: wall_street_level(revision.level), date: l(revision.source.published_on, format: :session))
    wall_street_source_link(revision.source, text)
  end

  def wall_street_forecast_note(year)
    level = wall_street_level(year.level)
    year.forecast.median? ? t("wall_street_forecasts.median", level: level) : level
  end

  def wall_street_forecast_text(forecast)
    level = wall_street_level(forecast.level)
    return t("wall_street_forecasts.sources.outlook", level: level, count: forecast.count) if forecast.outlook

    targets = if forecast.count
                t("wall_street_forecasts.sources.strategists",
                  count: forecast.count)
              else
                t("wall_street_forecasts.sources.all")
              end
    text = t("wall_street_forecasts.sources.#{forecast.measure}", level: level, targets: targets)
    if forecast.as_of
      t("wall_street_forecasts.sources.dated", text: text,
                                               date: l(forecast.as_of, format: :session))
    else
      text
    end
  end

  def wall_street_outlook_start_text(outlook)
    texts = { level: wall_street_level(outlook.level), change: article_percent(outlook.said), year: outlook.year - 1 }
    return t("wall_street_forecasts.outlook.start.year_end", **texts) unless outlook.as_of

    t("wall_street_forecasts.outlook.start.close", **texts, date: l(outlook.as_of, format: :session))
  end

  def wall_street_passed_text(outlook, live)
    passed = outlook.passed(live)
    key = passed.zero? ? "below_all" : "above"
    t("wall_street_forecasts.outlook.#{key}", count: passed, total: outlook.targets.size, as_of: as_of_text(live))
  end
end
