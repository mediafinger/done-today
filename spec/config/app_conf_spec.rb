require "rails_helper"

RSpec.describe AppConf do
  describe ".default_db_name_test" do
    it "is done_test without DONE_DB_NAME" do
      expect(described_class.default_db_name_test({})).to eq("done_test")
    end

    it "follows DONE_DB_NAME" do
      expect(described_class.default_db_name_test("DONE_DB_NAME" => "done_wt_fix")).to eq("done_wt_fix_test")
    end
  end

  describe ".worktree?" do
    let(:root) { Dir.mktmpdir }

    after { FileUtils.remove_entry(root) }

    it "is true for a .git file, as in a linked worktree" do
      File.write(File.join(root, ".git"), "gitdir: /elsewhere/.git/worktrees/fix\n")

      expect(described_class.worktree?(root)).to be(true)
    end

    it "is false for a .git directory, as in the main checkout" do
      Dir.mkdir(File.join(root, ".git"))

      expect(described_class.worktree?(root)).to be(false)
    end
  end

  describe ".guard_worktree_databases!" do
    def names(dev, test) = allow(described_class).to receive_messages(done_db_name: dev, done_db_name_test: test)

    it "stops a worktree on the main checkout's databases" do
      names("done_development", "done_test")

      expect { described_class.guard_worktree_databases!(worktree: true) }
        .to raise_error(KeyError, /done_development and done_test, prefix the command with DONE_DB_NAME/)
    end

    it "stops a worktree that shares only the test database" do
      names("done_wt_fix", "done_test")

      expect { described_class.guard_worktree_databases!(worktree: true) }.to raise_error(KeyError, /use done_test,/)
    end

    it "lets a worktree on its own databases pass" do
      names("done_wt_fix", "done_wt_fix_test")

      expect { described_class.guard_worktree_databases!(worktree: true) }.not_to raise_error
    end

    it "lets the main checkout use its databases" do
      names("done_development", "done_test")

      expect { described_class.guard_worktree_databases!(worktree: false) }.not_to raise_error
    end
  end
end
