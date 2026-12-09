class ProjectsController < ApplicationController
  before_action :set_project, only: %i[show edit update destroy]
  before_action :load_users, only: %i[new create edit update show]

  def index
    @projects = Project.includes(:creator, :members, :comments, :tasks).order(created_at: :desc, id: :desc)
    @lookup_name = params[:lookup_name]
    @ambiguous_matches = if @lookup_name.present?
      @projects.select { |p| p.name.downcase == @lookup_name.strip.downcase }
    else
      []
    end

    respond_to do |format|
      format.html
      format.json { render json: @projects.map { |p| project_json(p) } }
    end
  end

  def lookup
    if params[:project_id].present?
      redirect_to project_path(params[:project_id])
      return
    end

    query = params[:name].to_s.strip
    if query.blank?
      redirect_to projects_path, alert: "Enter a project name to look up."
      return
    end

    matches = Project.where("LOWER(name) = ?", query.downcase).order(:id)
    if matches.one?
      redirect_to project_path(matches.first)
    elsif matches.many?
      redirect_to projects_path(lookup_name: query),
        alert: "Ambiguous lookup: found #{matches.size} projects matching '#{query}'."
    else
      redirect_to projects_path, alert: "No project found matching '#{query}'."
    end
  end

  def show
    @all_projects = Project.order(:name, :id)
    @task = @project.tasks.build

    respond_to do |format|
      format.html
      format.json { render json: project_json(@project) }
    end
  end

  def new
    @project = Project.new(creator: current_user, status: "active")
    @project.member_ids = [ current_user.id ] if current_user
  end

  def create
    @project = Project.new(project_params)

    if @project.save
      respond_to do |format|
        format.html { redirect_to @project, notice: "Project '#{@project.name}' was successfully created." }
        format.json { render json: project_json(@project), status: :created, location: project_url(@project) }
      end
    else
      status_code = failure_status_for(@project)
      flash.now[:alert] = @project.errors.full_messages.to_sentence
      respond_to do |format|
        format.html { render :new, status: status_code }
        format.json { render json: { errors: @project.errors.full_messages, details: @project.errors.messages }, status: status_code }
      end
    end
  end

  def edit
  end

  def update
    if @project.update(project_params)
      respond_to do |format|
        format.html { redirect_to @project, notice: "Project '#{@project.name}' was successfully updated." }
        format.json { render json: project_json(@project), status: :ok }
      end
    else
      status_code = failure_status_for(@project)
      flash.now[:alert] = @project.errors.full_messages.to_sentence
      respond_to do |format|
        format.html { render :edit, status: status_code }
        format.json { render json: { errors: @project.errors.full_messages, details: @project.errors.messages }, status: status_code }
      end
    end
  end

  def destroy
    @project.destroy!
    respond_to do |format|
      format.html { redirect_to projects_path, status: :see_other, notice: "Project '#{@project.name}' was deleted." }
      format.json { head :no_content }
    end
  end

  private

  def set_project
    @project = Project.includes(:creator, :members, tasks: [ :assignee, { comments: :author } ]).find(params[:id])
  end

  def load_users
    @users = User.order(:id)
  end

  def project_params
    params.require(:project).permit(:name, :project_type, :estimated_time, :status, :creator_id, member_ids: [])
  end

  def failure_status_for(project)
    project.errors.of_kind?(:name, :taken) ? :conflict : :unprocessable_content
  end

  def project_json(project)
    {
      id: project.id,
      name: project.name,
      project_type: project.project_type,
      estimated_time: project.estimated_time&.to_f,
      status: project.status,
      creator_id: project.creator_id,
      creator_name: project.creator&.name,
      creator_in_members: project.creator_included_in_members?,
      member_ids: project.member_ids,
      members: project.members.map { |m| { id: m.id, name: m.name, email: m.email } }
    }
  end
end
