require "rails_helper"

RSpec.describe Participant do
  let(:project) { create(:project) }

  it "takes part in a project only once" do
    participant = create(:participant, project:)

    duplicate = described_class.new(project:, member: participant.member)

    expect(duplicate).not_to be_valid
    expect(duplicate.errors[:member]).to be_present
  end

  it "has to be a member of the project's org" do
    stranger = described_class.new(project:, member: create(:member))

    expect(stranger).not_to be_valid
    expect(stranger.errors[:member]).to be_present
  end

  describe "default_entry_status" do
    let(:participant) { create(:participant, project:) }

    it "is none unless set, the user's applies then" do
      expect(participant.reload.default_entry_status).to be_nil
    end

    it "takes a blank one as none" do
      participant.update!(default_entry_status: "doing")
      participant.update!(default_entry_status: "")

      expect(participant.reload.default_entry_status).to be_nil
    end

    it "refuses an unknown status" do
      expect(participant.update(default_entry_status: "someday")).to be(false)
    end
  end

  describe "guests" do
    let(:guest) { create(:participant, project:, member: create(:member, :guest, org: project.org)).member }

    it "refuses a guest as project lead" do
      participant = guest.participations.sole

      expect(participant.update(role: "lead")).to be(false)
      expect(participant.errors[:role]).to include("lead is not a project role for guests")
    end

    it "deactivates a guest whose last participation is removed" do
      guest.participations.sole.destroy!

      expect(guest.reload).to be_archived
    end

    it "keeps a guest with another participation active" do
      create(:participant, member: guest, project: create(:project, org: project.org))

      guest.participations.find_by!(project:).destroy!

      expect(guest.reload).not_to be_archived
    end

    it "leaves members without a project active" do
      member = create(:participant, project:).member

      member.participations.sole.destroy!

      expect(member.reload).not_to be_archived
    end
  end

  describe "#role" do
    it "takes part as participant by default" do
      expect(described_class.new.role).to eq("participant")
    end

    it "refuses an unknown role" do
      participant = build(:participant, project:, role: "owner")

      expect(participant).not_to be_valid
      expect(participant.errors[:role]).to include("owner is not a project role")
    end

    it "lists the roles weakest first, like the Postgres enum" do
      expect(described_class::VALID_ROLES).to eq(%w[observer participant lead])
      expect(ActiveRecord::Base.connection.select_values("SELECT unnest(enum_range(NULL::project_role))::text"))
        .to eq(described_class::VALID_ROLES)
    end
  end

  # removing someone from a project takes their access, not their history
  it "keeps the member's entries when destroyed" do
    participant = create(:participant, project:)
    entry = create(:entry, day: create(:day, project:), member: participant.member)

    participant.destroy!

    expect(Entry.exists?(entry.id)).to be(true)
    expect(project.entries).to include(entry)
  end


  it "takes the org from its project" do
    project = create(:project)

    expect(create(:participant, project:).org).to eq(project.org)
  end

  it "does not deactivate a guest when the whole project goes" do
    project = create(:project)
    guest = create(:participant, project:, member: create(:member, :guest, org: project.org)).member

    project.destroy!

    expect(guest.reload).not_to be_archived
  end
end
