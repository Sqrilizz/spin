defmodule SpinWeb.Router do
  use SpinWeb, :router

  import SpinWeb.UserAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :ensure_guest_id
    plug :fetch_live_flash
    plug :put_root_layout, html: {SpinWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :fetch_current_scope_for_user
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", SpinWeb do
    get "/healthz", HealthController, :index
  end

  scope "/", SpinWeb do
    pipe_through :browser

    live_session :public,
      layout: {SpinWeb.Layouts, :app},
      on_mount: [{SpinWeb.UserAuth, :mount_current_scope}] do
      live "/", HomeLive, :index
    end

    live_session :participant,
      layout: {SpinWeb.Layouts, :app},
      on_mount: [{SpinWeb.UserAuth, :mount_current_scope}] do
      live "/w/:code", EventJoinLive, :show
    end

    live_session :screen,
      layout: false,
      on_mount: [{SpinWeb.UserAuth, :mount_current_scope}] do
      live "/w/:code/screen", EventScreenLive, :show
    end

    live_session :host,
      layout: {SpinWeb.Layouts, :app},
      on_mount: [
        {SpinWeb.UserAuth, :mount_current_scope},
        {SpinWeb.UserAuth, :require_authenticated}
      ] do
      live "/events", EventIndexLive, :index
      live "/events/:id", EventHostLive, :show
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", SpinWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:spin, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: SpinWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  defp ensure_guest_id(conn, _opts) do
    if get_session(conn, :guest_id) do
      conn
    else
      guest_id = :crypto.strong_rand_bytes(18) |> Base.url_encode64(padding: false)
      put_session(conn, :guest_id, guest_id)
    end
  end

  ## Authentication routes

  scope "/", SpinWeb do
    pipe_through [:browser, :redirect_if_user_is_authenticated]

    get "/users/register", UserRegistrationController, :new
    post "/users/register", UserRegistrationController, :create
  end

  scope "/", SpinWeb do
    pipe_through [:browser, :require_authenticated_user]

    get "/users/settings", UserSettingsController, :edit
    put "/users/settings", UserSettingsController, :update
    put "/users/settings/username", UserSettingsController, :update_username
    get "/users/settings/confirm-email/:token", UserSettingsController, :confirm_email
  end

  scope "/", SpinWeb do
    pipe_through [:browser]

    get "/users/log-in", UserSessionController, :new
    get "/users/log-in/:token", UserSessionController, :confirm
    post "/users/log-in", UserSessionController, :create
    delete "/users/log-out", UserSessionController, :delete
  end
end
