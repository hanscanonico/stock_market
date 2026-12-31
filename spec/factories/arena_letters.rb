# frozen_string_literal: true

FactoryBot.define do
  factory :arena_letter, class: "Arena::Letter" do
    round factory: %i[arena_round settled]
    model { "claude-opus-5-6" }
    status { "published" }
    facts { {} }
    reasons_en { "I bought Fortinet for firewall demand, and Generac for the storm season." }
    reasons_fr { "J'ai acheté Fortinet pour la demande de pare-feu, et Generac pour la saison des tempêtes." }
    mistakes_en { "I was wrong about Generac: the storms never came." }
    mistakes_fr { "Je me suis trompé sur Generac\u00a0: les tempêtes ne sont pas venues." }
  end
end
