# frozen_string_literal: true

module HomeHeroHelper
  def home_hero_entries(hero)
    [[t("nav.screener"), t("homepage.hero.screener"), screeners_path],
     [t("nav.movers"), t("homepage.hero.movers"), movers_path],
     [t("homepage.hero.industries"), t("homepage.hero.industries_text"), stock_groups_path],
     [t("arena.claude.headline"), arena_claude_answer(hero.claude), arena_claude_path],
     [t("nav.alpha_arena"), t("homepage.hero.leaderboard"), alpha_arena_path],
     [t("nav.investment_simulation"), t("homepage.hero.simulation"), investment_simulations_path]]
  end
end
