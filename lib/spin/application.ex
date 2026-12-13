defmodule Spin.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      SpinWeb.Telemetry,
      Spin.Repo,
      {DNSCluster, query: Application.get_env(:spin, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Spin.PubSub},
      {Registry, keys: :unique, name: Spin.Rooms.Registry},
      {DynamicSupervisor, strategy: :one_for_one, name: Spin.Rooms.Supervisor},
      SpinWeb.Endpoint
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Spin.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    SpinWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
