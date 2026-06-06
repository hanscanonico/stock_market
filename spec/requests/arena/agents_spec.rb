# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::Agents", type: :request do
  let(:pro)  { create(:user, :pro) }
  let(:free) { create(:user) }

  describe "GET /alpha-arena/agents/new" do
    it "redirects a free user to the subscription page" do
      sign_in free
      get new_arena_agent_path

      expect(response).to redirect_to(new_subscription_path)
    end

    it "renders the form for a pro user" do
      sign_in pro
      get new_arena_agent_path

      expect(response).to have_http_status(:ok)
    end

    it "redirects a guest to sign in" do
      get new_arena_agent_path

      expect(response).to redirect_to(new_user_session_path)
    end
  end

  describe "POST /alpha-arena/agents" do
    let(:private_params) do
      { name: "Req Bot", strategy_key: "oversold_rsi", public: "0", config: { top_n: "4" } }
    end

    context "as a pro user" do
      before { sign_in pro }

      it "creates a private continuous agent and redirects to its page" do
        expect { post arena_agents_path, params: private_params }
          .to change { pro.arena_agents.count }.by(1)

        agent = pro.arena_agents.sole
        expect(agent).to have_attributes(public?: false, horizon: "continuous")
        expect(agent.config["top_n"]).to eq(4)
        expect(response).to redirect_to(alpha_arena_agent_path(agent))
      end

      it "creates a public agent on the chosen horizon" do
        post arena_agents_path,
             params: { name: "Public Req", strategy_key: "momentum_5d", public: "1", horizon: "week" }

        expect(pro.arena_agents.sole).to have_attributes(public?: true, horizon: "week")
      end

      it "re-renders the form with errors on invalid input" do
        expect { post arena_agents_path, params: private_params.merge(name: "") }
          .not_to(change { Arena::Agent.count })

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "as a free user" do
      before { sign_in free }

      it "does not create an agent and redirects to the subscription page" do
        expect { post arena_agents_path, params: private_params }
          .not_to(change { Arena::Agent.count })

        expect(response).to redirect_to(new_subscription_path)
      end
    end
  end

  describe "DELETE /alpha-arena/agents/:id" do
    it "lets an owner delete their agent" do
      agent = create(:arena_agent, :private_agent, user: pro)
      sign_in pro

      expect { delete arena_agent_path(agent) }
        .to change { Arena::Agent.exists?(agent.id) }.from(true).to(false)
    end

    it "does not let a user delete someone else's agent" do
      agent = create(:arena_agent, :private_agent, user: pro)
      sign_in create(:user, :pro)

      delete arena_agent_path(agent)

      expect(response).to have_http_status(:not_found)
      expect(Arena::Agent.exists?(agent.id)).to be true
    end
  end
end
