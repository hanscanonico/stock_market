# frozen_string_literal: true

module AccessTokensHelper
  def access_token_dates(token)
    created = t("access_tokens.tokens.created", date: session_date(token.created_at))
    used = token.last_used_at
    last = used ? t("access_tokens.tokens.used", date: session_date(used)) : t("access_tokens.tokens.unused")
    "#{created} #{last}"
  end

  private

  def session_date(time) = l(time.to_date, format: :session)
end
