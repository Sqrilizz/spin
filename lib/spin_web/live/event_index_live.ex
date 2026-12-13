defmodule SpinWeb.EventIndexLive do
  use SpinWeb, :live_view

  import SpinWeb.WheelUI

  alias Spin.Events
  alias Spin.Events.Event

  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user
    events = Events.list_hosted_events(user.id)
    latest_winners = Events.latest_winners(Enum.map(events, & &1.id))
    joined_events = Events.list_joined_events(user.id)
    joined_winners = Events.latest_winners(Enum.map(joined_events, & &1.id))

    {:ok,
     assign(socket,
       page_title: "Your events",
       events: events,
       joined_events: joined_events,
       latest_winners: latest_winners,
       joined_winners: joined_winners,
       form: Events.change_event(%Event{}) |> to_form()
     )}
  end

  def handle_event("create", %{"event" => attrs}, socket) do
    user = socket.assigns.current_scope.user

    case Events.create_event(user, attrs) do
      {:ok, event} ->
        {:noreply, push_navigate(socket, to: "/events/#{event.id}")}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  def render(assigns) do
    ~H"""
    <div class="page">
      <div class="page-head">
        <div>
          <h1 class="display-title page-title">Your events</h1>
          <p>Every wheel has its own code, players and winner history.</p>
        </div>
        <a href="#new" class="btn btn-primary">New event</a>
      </div>

      <div :if={@events == []} class="panel">
        <p class="muted">
          No events yet. Create your first wheel below and share the code with your players.
        </p>
      </div>

      <div :if={@events != []} class="event-grid">
        <article :for={event <- @events} class="event-card">
          <div class="flex items-start justify-between gap-3">
            <h3>{event.title}</h3>
            <span class="event-code">{event.code}</span>
          </div>
          <p :if={event.description} class="muted line-clamp-2 text-sm">{event.description}</p>
          <div class="event-meta">
            <span>{player_count(length(event.participants))}</span>
            <span>{Calendar.strftime(event.inserted_at, "%d %b %Y")}</span>
          </div>
          <div class="event-footer">
            <span :if={winner = @latest_winners[event.id]} class="muted">
              Last winner: <strong class="text-base-content">{winner.display_name}</strong>
            </span>
            <span :if={!@latest_winners[event.id]} class="muted">No spins yet</span>
            <.link href={~p"/events/#{event.id}"} class="btn btn-primary btn-sm">Open</.link>
          </div>
        </article>
      </div>

      <section :if={@joined_events != []} class="mt-10">
        <h2 class="panel-title mb-4 text-2xl">Wheels you joined</h2>
        <div class="event-grid">
          <article :for={event <- @joined_events} class="event-card">
            <div class="flex items-start justify-between gap-3">
              <h3>{event.title}</h3>
              <span class="event-code">{event.code}</span>
            </div>
            <div class="event-meta">
              <span>{player_count(length(event.participants))}</span>
            </div>
            <div class="event-footer">
              <span :if={winner = @joined_winners[event.id]} class="muted">
                Last winner: <strong class="text-base-content">{winner.display_name}</strong>
              </span>
              <span :if={!@joined_winners[event.id]} class="muted">No spins yet</span>
              <.link href={~p"/w/#{event.code}"} class="btn btn-ghost btn-sm">Open</.link>
            </div>
          </article>
        </div>
      </section>

      <section id="new" class="panel mt-10 max-w-xl">
        <p class="eyebrow">New event</p>
        <h2 class="panel-title mb-6 text-2xl">Create a wheel</h2>

        <.form for={@form} id="create-event" phx-submit="create" class="form-stack">
          <.input
            field={@form[:title]}
            label="Event title"
            maxlength="80"
            placeholder="Friday community spin"
            required
          />
          <.input
            field={@form[:description]}
            type="textarea"
            label="Description"
            maxlength="240"
            placeholder="Optional note for the event"
          />
          <.button class="btn btn-primary" phx-disable-with="Creating...">Create event</.button>
        </.form>
      </section>
    </div>
    """
  end
end
