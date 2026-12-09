class CommentsController < ApplicationController
  before_action :set_project
  before_action :set_task
  before_action :set_comment, only: :destroy

  def create
    @comment = @task.comments.build(comment_params)
    @comment.author ||= current_user

    if @comment.save
      respond_to do |format|
        format.html { redirect_back fallback_location: project_task_path(@project, @task), notice: "Comment posted." }
        format.json { render json: @comment, status: :created }
      end
    else
      @users = User.order(:id)
      flash.now[:alert] = @comment.errors.full_messages.to_sentence
      respond_to do |format|
        format.html do
          if params[:return_to] == "task"
            render "tasks/show", status: :unprocessable_content
          else
            @project = Project.includes(:creator, :members, tasks: [ :assignee, { comments: :author } ]).find(@project.id)
            @all_projects = Project.order(:name, :id)
            @task_with_comment_error = @task
            @task = @project.tasks.build
            render "projects/show", status: :unprocessable_content
          end
        end
        format.json { render json: { errors: @comment.errors.full_messages }, status: :unprocessable_content }
      end
    end
  end

  def destroy
    @comment.destroy!
    respond_to do |format|
      format.html { redirect_back fallback_location: project_task_path(@project, @task), status: :see_other, notice: "Comment deleted." }
      format.json { head :no_content }
    end
  end

  private

  def set_project
    @project = Project.find(params[:project_id])
  end

  def set_task
    @task = @project.tasks.find(params[:task_id])
  end

  def set_comment
    @comment = @task.comments.find(params[:id])
  end

  def comment_params
    params.require(:comment).permit(:body, :author_id)
  end
end
