maya = User.find_or_create_by!(email: "maya.lin@example.com") do |u|
  u.name = "Maya Lin"
  u.role = "admin"
end

devon = User.find_or_create_by!(email: "devon.brooks@example.com") do |u|
  u.name = "Devon Brooks"
  u.role = "member"
end

priya = User.find_or_create_by!(email: "priya.nair@example.com") do |u|
  u.name = "Priya Nair"
  u.role = "member"
end

samir = User.find_or_create_by!(email: "samir.patel@example.com") do |u|
  u.name = "Samir Patel"
  u.role = "member"
end

beacon = Project.find_or_create_by!(name: "Beacon Redesign") do |p|
  p.project_type = "client_billable"
  p.estimated_time = 42.5
  p.status = "active"
  p.creator = maya
end
[ maya, devon, priya ].each do |member|
  beacon.project_memberships.find_or_create_by!(user: member)
end
beacon_audit = beacon.tasks.find_or_create_by!(title: "Audit client onboarding copy") do |t|
  t.state = "done"
  t.assignee = maya
end
beacon_wireframe = beacon.tasks.find_or_create_by!(title: "Wireframe billing summary card") do |t|
  t.state = "in_progress"
  t.assignee = devon
end
beacon.tasks.find_or_create_by!(title: "Verify WCAG contrast tokens") do |t|
  t.state = "todo"
  t.assignee = priya
end
beacon_audit.comments.find_or_create_by!(author: maya, body: "Kickoff notes uploaded; billing scope confirmed at 42.5 hours.")
beacon_wireframe.comments.find_or_create_by!(author: devon, body: "Shared initial wireframe layout for review.")

sandbox = Project.find_or_create_by!(name: "DevPortal Sandbox") do |p|
  p.project_type = "internal_sandbox"
  p.estimated_time = 16
  p.status = "active"
  p.creator = devon
end
[ devon, samir ].each do |member|
  sandbox.project_memberships.find_or_create_by!(user: member)
end
sandbox_bench = sandbox.tasks.find_or_create_by!(title: "Benchmark API token middleware") do |t|
  t.state = "todo"
  t.assignee = samir
end
sandbox.tasks.find_or_create_by!(title: "Document local seed reset flow") do |t|
  t.state = "done"
  t.assignee = devon
end
sandbox_bench.comments.find_or_create_by!(author: samir, body: "Baseline p95 latency recorded; testing token cache next.")

oss = Project.find_or_create_by!(name: "TurboTable OSS") do |p|
  p.project_type = "open_source"
  p.estimated_time = 24
  p.status = "active"
  p.creator = priya
end
[ priya, maya, samir ].each do |member|
  oss.project_memberships.find_or_create_by!(user: member)
end
oss_sort = oss.tasks.find_or_create_by!(title: "Add keyboard sorting tests") do |t|
  t.state = "todo"
  t.assignee = priya
end
oss.tasks.find_or_create_by!(title: "Publish release changelog draft") do |t|
  t.state = "todo"
end
oss_sort.comments.find_or_create_by!(author: priya, body: "Looking for feedback on zero-config column filters.")
