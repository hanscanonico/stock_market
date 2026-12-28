# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::Agents" do
  let(:pro)  { create(:user, :pro) }
  let(:free) { create(:user) }

  describe "GET /alpha-arena/agents/new" do
    it "renders the form for a free user's first agent" do
      sign_in free
      get new_arena_agent_path

      expect(response).to have_http_status(:ok)
    end

    it "sends a free user to the pricing page once their one agent is running" do
      create(:arena_agent, :private_agent, user: free)
      sign_in free
      get new_arena_agent_path

      expect(response).to redirect_to(new_subscription_path)
      expect(flash[:alert]).to include("1 live agent")
    end

    it "sends a pro user with as many agents as fair use allows back to them, not to the pricing page" do
      stub_const("Entitlement::MOST_ARENA_AGENTS", 2)
      create_list(:arena_agent, 2, :private_agent, user: pro)
      sign_in pro
      get new_arena_agent_path

      expect(response).to redirect_to(arena_agents_path)
      expect(flash[:alert]).to eq("You already run 2 agents, as many as an account can have. Delete one to make room.")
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

      def errors_shown = response.parsed_body.css("[role=alert] p").map(&:text)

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
          .not_to(change(Arena::Agent, :count))

        expect(response).to have_http_status(:unprocessable_content)
      end

      context "with a horizon the list does not hold" do
        let(:odd_params) { { name: "Odd Bot", strategy_key: "momentum_5d", public: "1", horizon: "fortnight" } }

        it "re-renders the form with one error and the name kept" do
          expect { post arena_agents_path, params: odd_params }.not_to(change(Arena::Agent, :count))

          expect(response).to have_http_status(:unprocessable_content)
          expect(errors_shown).to eq(["Horizon is not one of the choices on offer"])
          expect(response.parsed_body.at_css("input[name='name']")["value"]).to eq("Odd Bot")
        end

        it "names the error in French" do
          post arena_agents_path, params: odd_params, headers: { "Accept-Language" => "fr" }

          expect(response).to have_http_status(:unprocessable_content)
          expect(errors_shown).to eq(["Horizon ne fait pas partie des choix proposés"])
        end
      end

      it "names a blank horizon once" do
        post arena_agents_path, params: { name: "Blank Bot", strategy_key: "momentum_5d", public: "1", horizon: "" }

        expect(errors_shown).to eq(["Horizon can't be blank"])
      end

      ["text/vnd.turbo-stream.html", "application/json"].each do |accept|
        it "answers a failed save with the form to a request accepting only #{accept}" do
          post arena_agents_path, params: private_params.merge(name: ""), headers: { "Accept" => accept }

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.media_type).to eq("text/html")
          expect(response.parsed_body.at_css("form[action='#{arena_agents_path}']")).to be_present
        end
      end
    end

    context "as a free user" do
      before { sign_in free }

      it "creates the first agent, and refuses a second" do
        expect { post arena_agents_path, params: private_params }.to change { free.arena_agents.count }.by(1)

        expect { post arena_agents_path, params: private_params }
          .not_to(change(Arena::Agent, :count))

        expect(response).to redirect_to(new_subscription_path)
      end

      it "refuses a public agent" do
        expect { post arena_agents_path, params: private_params.merge(public: "1", horizon: "week") }
          .not_to(change(Arena::Agent, :count))

        expect(response.body).to include("Public agents are a Pro feature")
      end
    end
  end

  describe "PATCH /alpha-arena/agents/:id" do
    let(:agent) { create(:arena_agent, :private_agent, user: pro) }

    it "switches an owner's trade emails off and on" do
      sign_in pro

      expect { patch arena_agent_path(agent), params: { agent: { email_trades: false } } }
        .to change { agent.reload.email_trades }.from(true).to(false)
      expect { patch arena_agent_path(agent), params: { agent: { email_trades: true } } }
        .to change { agent.reload.email_trades }.from(false).to(true)
      expect { patch arena_agent_path(agent), params: { agent: { email_trades: "" } } }
        .to change { agent.reload.email_trades }.from(true).to(false)
    end

    it "does not let a user change someone else's agent" do
      sign_in create(:user, :pro)
      patch arena_agent_path(agent), params: { agent: { email_trades: false } }

      expect(response).to have_http_status(:not_found)
      expect(agent.reload.email_trades).to be(true)
    end
  end

  context "with an agent paused since Pro ended" do
    let(:member) { create(:user, :pro) }
    let!(:running) { create(:arena_agent, :private_agent, user: member, name: "Dip Buyer") }
    let!(:paused) { create(:arena_agent, :private_agent, user: member, name: "Nova", paused_at: Time.utc(2027, 1, 4, 14)) }

    def row(agent) = response.parsed_body.at_css("##{ActionView::RecordIdentifier.dom_id(agent)}")
    def choose_buttons = response.parsed_body.css("form[action='#{resume_arena_agent_path(paused)}'] button")

    before do
      member.update!(plan: :free)
      sign_in member
    end

    it "says so in the list and on its page, and offers to run it instead", :aggregate_failures do
      get arena_agents_path
      expect(response.parsed_body.text).to include("Live agents: 1 of 1")
      expect(row(paused).text).to include("Paused", "No round under way")
      expect(row(running).text).not_to include("Paused", "Run this one instead")
      expect(choose_buttons.sole["aria-label"]).to eq("Run this one instead: Nova")

      get alpha_arena_agent_path(paused)
      expect(response.parsed_body.at_css(".gate-notice").text.squish)
        .to include("Paused since January 4, 2027: the free plan runs 1 agent at a time.", "Upgrade to Pro")
      expect(choose_buttons.sole.text).to eq("Run this one instead")
    end

    it "runs it once the other is deleted" do
      expect { delete arena_agent_path(running) }.to change { paused.reload.paused? }.from(true).to(false)
    end

    it "lets nobody else choose", :aggregate_failures do
      sign_in create(:user, :pro)
      post resume_arena_agent_path(paused)

      expect(response).to have_http_status(:not_found)
      expect(paused.reload).to be_paused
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
