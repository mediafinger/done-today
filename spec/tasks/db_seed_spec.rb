require "rails_helper"

# db/seeds.rb runs in development only, here on the empty test database, in the example's transaction
RSpec.describe "db:seed" do
  def seed = Rails.application.load_seed

  before { allow(AppConf).to receive(:environment).and_return("development") }

  it "seeds both orgs, with participants, days and entries in each project" do
    expect { seed }.to output(/all done/).to_stdout

    andy = User.find_by!(email: "andy@example.com")
    expect(andy.memberships.flat_map(&:participations).map { it.project.org.name }).to contain_exactly("Demo", "Lyvo")
    expect(Project.all.map { [ it.name, it.participants.count, it.days.any? ] })
      .to contain_exactly([ "example project", 2, true ], [ "2026 V1", 1, true ])
    expect(Entry.count).to be_positive
  end

  it "refuses to run on a database that holds records" do
    create(:org)

    expect { seed }.to raise_error(SystemExit).and output(/Refusing to seed/).to_stderr
  end
end
