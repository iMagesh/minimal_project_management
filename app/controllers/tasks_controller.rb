class TasksController < ApplicationController
  before_action :set_project
  before_action :set_task, only: %i[show update destroy]

  def show
    @users = User.order(:id)
    @comment = @task.comments.build(author: current_user)

    respond_to do |format|
      format.html
      format.json { render json: task_json(@task) }
    end
  end

  def create
    @task = @project.tasks.build(task_params)

    if @task.save
      respond_to do |format|
        format.html { redirect_to @project, notice: "Task added." }
        format.json { render json: task_json(@task), status: :created }
      end
    else
      @all_projects = Project.order(:name, :id)
      @users = User.order(:id)
      flash.now[:alert] = @task.errors.full_messages.to_sentence
      respond_to do |format|
        format.html { render "projects/show", status: :unprocessable_content }
        format.json { render json: { errors: @task.errors.full_messages }, status: :unprocessable_content }
      end
    end
  end

  def update
    attributes = if params[:toggle].present?
      { state: @task.toggled_state }
    else
      task_params
    end

    if @task.update(attributes)
      respond_to do |format|
        format.html { redirect_back fallback_location: project_path(@project), status: :see_other, notice: "Task updated." }
        format.json { render json: task_json(@task), status: :ok }
      end
    else
      redirect_back fallback_location: project_path(@project), status: :unprocessable_content, alert: @task.errors.full_messages.to_sentence
    end
  end

  def destroy
    @task.destroy!
    respond_to do |format|
      format.html { redirect_to @project, status: :see_other, notice: "Task deleted." }
      format.json { head :no_content }
    end
  end

  private

  def set_project
    @project = Project.find(params[:project_id])
  end

  def set_task
    @task = @project.tasks.includes(:assignee, comments: :author).find(params[:id])
  end

  def task_params
    params.require(:task).permit(:title, :state, :assignee_id)
  end

  def task_json(task)
    {
      id: task.id,
      project_id: task.project_id,
      title: task.title,
      state: task.state,
      assignee_id: task.assignee_id,
      assignee_name: task.assignee&.name,
      comments: task.comments.select(&:persisted?).map do |c|
        { id: c.id, body: c.body, author_id: c.author_id, author_name: c.author.name }
      end
    }
  end
end
