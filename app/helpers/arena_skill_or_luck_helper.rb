# frozen_string_literal: true

module ArenaSkillOrLuckHelper
  # Rounded down: 99.9% must not read as every case.
  def arena_random_share(pct) = arena_share(pct.floor)

  def arena_skill_or_luck_answer(page)
    rare = page.rare.size
    tally = t("arena.skill_or_luck.tally", count: rare, rare: arena_count(rare), total: arena_count(page.total),
                                           by_luck: arena_count(page.by_luck.round))
    "#{tally} #{t(page.beyond_luck? ? 'beyond' : 'within', scope: 'arena.skill_or_luck')}"
  end

  def arena_first_by_dates(leader, strategies:)
    t("arena.skill_or_luck.groups.first", strategy: leader.subject.name, share: arena_random_share(leader.typical_pct),
                                          count: leader.ahead, ahead: arena_count(leader.ahead),
                                          total: arena_count(leader.total), strategies: strategies)
  end

  # A link to the test, in bold green when chance rarely does as well.
  def arena_test_random_share(test)
    return "—" unless test&.random_dates

    share = arena_random_share(test.random_beaten_pct)
    rare = test.random_dates.verdict == :rare
    label = "#{test.example.name}: #{share}"
    label = t("arena.skill_or_luck.every_test.rare", result: label) if rare
    link_to share, arena_example_path(**test.example.path_params),
            class: ("arena-beat-holding" if rare), aria: { label: label }
  end
end
