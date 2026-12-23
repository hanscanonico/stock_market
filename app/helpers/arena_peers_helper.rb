# frozen_string_literal: true

module ArenaPeersHelper
  def arena_peers_answer(peers)
    figures = { total: peers.total, asset: peers.asset_in_text }
    return t("arena.peers.all_ahead", **figures) if peers.ahead == peers.total

    t("arena.peers.answer", count: peers.ahead, **figures)
  end

  def arena_peer_name(row)
    case row.kind
    when :own then t("arena.peers.own")
    when :holding then t("arena.examples.single.holding")
    else link_to(row.example.template.name, arena_example_path(**row.example.path_params))
    end
  end
end
