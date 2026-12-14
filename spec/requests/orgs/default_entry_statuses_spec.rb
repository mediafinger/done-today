require "rails_helper"

RSpec.describe "Orgs::DefaultEntryStatuses" do
  let(:participant) { create(:participant) }
  let(:org) { participant.org }
  let(:project) { participant.project }

  def page = Nokogiri::HTML(response.body)

  def select_in(project)
    page.at_css("form[action='#{default_entry_status_path(org, project)}'] select[name='participant[default_entry_status]']")
  end

  before { sign_in(participant.member.user) }

  describe "PATCH /:org/:project/default_entry_status" do
    it "overrides the user's default in the project" do
      patch default_entry_status_path(org, project), params: { participant: { default_entry_status: "done" } }

      expect(participant.reload.default_entry_status).to eq("done")
      expect(response).to redirect_to(org_settings_path(org))
      expect(flash[:notice]).to eq("New entries in #{project.name} start as done.")
    end

    it "drops the override for a blank status" do
      participant.update!(default_entry_status: "done")

      patch default_entry_status_path(org, project), params: { participant: { default_entry_status: "" } }

      expect(participant.reload.default_entry_status).to be_nil
      expect(flash[:notice]).to eq("New entries in #{project.name} start as todo, your account's default.")
    end

    it "refuses an unknown status" do
      patch default_entry_status_path(org, project), params: { participant: { default_entry_status: "someday" } }

      expect(participant.reload.default_entry_status).to be_nil
      expect(flash[:alert]).to be_present
    end

    it "changes only the signed-in member's participation" do
      colleague = create(:participant, project:)

      patch default_entry_status_path(org, project), params: { participant: { default_entry_status: "done" } }

      expect(colleague.reload.default_entry_status).to be_nil
    end
  end

  describe "GET /:org/settings" do
    it "offers the override for a project the member logs in, the current one selected" do
      participant.update!(default_entry_status: "doing")
      participant.member.user.update!(default_entry_status: "done")

      get org_settings_path(org)

      select = select_in(project)
      expect(select.css("option").map { [ it["value"].to_s, it.text ] })
        .to eq([ [ "", "account default (done)" ], %w[todo todo], %w[doing doing], %w[done done] ])
      expect(select.at_css("option[selected]")["value"]).to eq("doing")
    end

    it "offers none for a project the member only observes or does not take part in" do
      observed = create(:participant, :observer, project: create(:project, org:), member: participant.member).project
      other = create(:project, org:)

      get org_settings_path(org)

      expect(select_in(observed)).to be_nil
      expect(select_in(other)).to be_nil
    end
  end
end
