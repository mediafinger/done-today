require "rails_helper"

RSpec.describe "Users::DefaultEntryStatuses" do
  let(:user) { create(:user) }

  def page = Nokogiri::HTML(response.body)

  it "redirects PATCH /user/default_entry_status without a session to the login" do
    patch user_default_entry_status_path, params: { user: { default_entry_status: "done" } }

    expect(response).to redirect_to(new_session_path)
  end

  context "when signed in" do
    before { sign_in(user) }

    it "stores the default status on the user" do
      patch user_default_entry_status_path, params: { user: { default_entry_status: "done" } }

      expect(user.reload.default_entry_status).to eq("done")
      expect(response).to redirect_to(edit_user_path)
      expect(flash[:notice]).to eq("New entries start as done.")
    end

    it "refuses an unknown status" do
      patch user_default_entry_status_path, params: { user: { default_entry_status: "someday" } }

      expect(user.reload.default_entry_status).to eq("todo")
      expect(flash[:alert]).to be_present
    end

    it "offers the three states on the account page, the user's own checked" do
      user.update!(default_entry_status: "doing")

      get edit_user_path

      form = page.at_css("form[action='#{user_default_entry_status_path}']")
      expect(form.css("input[type=radio][name='user[default_entry_status]']").map { it["value"] }).to eq(%w[todo doing done])
      expect(form.at_css("input[type=radio][checked]")["value"]).to eq("doing")
    end
  end
end
