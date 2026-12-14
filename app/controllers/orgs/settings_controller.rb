module Orgs
  # The user's settings on /settings, with an org's on /:org_slug/settings.
  #
  class SettingsController < ApplicationController
    # AdminPolicy asks for the user, for the admin links
    authorize :user, through: :current_user

    before_action :set_current_org, if: -> { params[:org_slug] }

    # the user's own settings, the projects are scoped
    skip_verify_authorized

    def show
      @projects = authorized_scope(Project.all).active.order(:name)
      # the projects to log in, each may override the user's default_entry_status
      @participations = current_member.participations.where(role: ProjectPolicy::WRITE_ROLES).index_by(&:project_id) if current_org
      @orgs = current_user.orgs.merge(Member.active).order(:name)
      @admins = User.where(admin: true).order(:name) if allowed_to?(:access?, :admin)
    end
  end
end
