require "test_helper"

class ProjectManagementFlowTest < ActionDispatch::IntegrationTest
  setup do
    @maya = User.create!(name: "Maya Lin", email: "maya.lin@example.com", role: "admin")
    @devon = User.create!(name: "Devon Brooks", email: "devon.brooks@example.com", role: "member")
  end

  test "HTML and JSON project creation return expected status codes" do
    # 422 on invalid HTML submit
    post projects_path, params: { project: { name: "", project_type: "", estimated_time: -1 } }
    assert_response :unprocessable_content

    # 201 on valid JSON create
    post projects_path(format: :json), params: {
      project: {
        name: "Apollo",
        project_type: "client_billable",
        estimated_time: 12.5,
        creator_id: @maya.id,
        member_ids: [ @devon.id ]
      }
    }
    assert_response :created
    body = JSON.parse(response.body)
    assert_equal "Apollo", body["name"]
    assert_equal false, body["creator_in_members"]

    # 409 on sequential exact duplicate name
    post projects_path(format: :json), params: {
      project: { name: "Apollo", project_type: "client_billable", estimated_time: 5 }
    }
    assert_response :conflict

    # Case-variant succeeds and lookup flags ambiguity
    post projects_path, params: {
      project: { name: "apollo", project_type: "open_source", estimated_time: 5, creator_id: @maya.id }
    }
    assert_response :found

    get lookup_projects_path(name: "apollo")
    assert_redirected_to projects_path(lookup_name: "apollo")
  end

  test "projects -> tasks -> comments, users, and cascade deletes work end to end" do
    get users_path
    assert_response :success

    post users_path, params: { user: { name: "Priya Nair", email: "priya.nair@example.com", role: "member" } }
    assert_response :found
    priya = User.find_by!(email: "priya.nair@example.com")
    get user_path(priya)
    assert_response :success

    project = Project.create!(name: "Beacon", project_type: "internal_sandbox", estimated_time: 8, creator: @maya)
    project.members << @maya

    # Task create, show, and toggle
    post project_tasks_path(project), params: { task: { title: "Check seed", state: "todo", assignee_id: priya.id } }
    assert_response :found
    task = project.tasks.last

    get project_task_path(project, task)
    assert_response :success
    assert_includes response.body, "Check seed"

    patch project_task_path(project, task, toggle: true)
    assert_response :see_other
    assert_equal "done", task.reload.state

    # Comment create nested under task (invalid 422 + valid)
    post project_task_comments_path(project, task), params: { comment: { body: "", author_id: @devon.id }, return_to: "task" }
    assert_response :unprocessable_content

    post project_task_comments_path(project, task), params: { comment: { body: "Ready for review", author_id: @devon.id } }
    assert_response :found
    assert_equal 1, task.comments.count
    assert_equal 1, project.comments.count

    # Comment delete
    comment = task.comments.last
    assert_difference -> { Comment.count } => -1 do
      delete project_task_comment_path(project, task, comment)
    end
    assert_response :see_other

    # Add another comment and verify project cascade delete removes tasks, comments, and memberships
    task.comments.create!(body: "Cascade check", author: @maya)
    assert_difference -> { Project.count } => -1, -> { Task.count } => -1, -> { Comment.count } => -1, -> { ProjectMembership.count } => -1 do
      delete project_path(project)
    end
    assert_response :see_other
  end
end
