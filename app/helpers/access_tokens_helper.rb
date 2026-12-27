# frozen_string_literal: true

module AccessTokensHelper
  def access_token_dates(token)
    created = t("access_tokens.tokens.created", date: written_date(token.created_at.to_date))
    used = token.last_used_at
    last = used ? t("access_tokens.tokens.used", date: written_date(used.to_date)) : t("access_tokens.tokens.unused")
    "#{created} #{last}"
  end

  def connected_assistant_details(connection)
    used = t("connected_assistants.used", date: written_date(connection.last_used_at.to_date))
    [connection.site, used].compact.join(" · ")
  end
end
