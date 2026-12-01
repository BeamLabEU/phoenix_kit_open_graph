defmodule PhoenixKitOG.Test.Router do
  @moduledoc """
  Minimal Router for the LiveView test suite. Routes match the URLs the OG
  admin LiveViews are mounted at in production (`/admin/open-graph`,
  `.../assignments`, `.../new` and `.../:uuid/edit` — core 3.x returns the
  admin paths without a locale prefix) so `live/2` calls work with a
  production-ish URL shape.
  """

  use Phoenix.Router

  import Phoenix.LiveView.Router

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, {PhoenixKitOG.Test.Layouts, :root})
    plug(:protect_from_forgery)
  end

  scope "/admin/open-graph", PhoenixKitOG.Web do
    pipe_through(:browser)

    live_session :og_test,
      layout: {PhoenixKitOG.Test.Layouts, :app},
      on_mount: {PhoenixKitOG.Test.Hooks, :assign_scope} do
      live("/", TemplatesLive, :index, as: :og_templates)
      live("/assignments", AssignmentsLive, :index, as: :og_assignments)
      live("/new", EditorLive, :new, as: :og_new_template)
      live("/:uuid/edit", EditorLive, :edit, as: :og_editor)
    end
  end
end
