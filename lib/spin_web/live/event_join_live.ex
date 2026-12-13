defmodule SpinWeb.EventJoinLive do
  use SpinWeb, :live_view

  import SpinWeb.WheelUI

  alias Spin.{Events, Rooms}
  alias SpinWeb.EventLinks

  def mount(%{"code" => code}, _session, socket) do
    case Events.get_event_by_code(code) do
      nil ->
        {:ok,
         socket
         |> put_flash(:error, "No wheel found with that code.")
         |> push_navigate(to: ~p"/")}

      event ->
        if connected?(socket), do: Events.subscribe(event.id)

        user = current_user(socket)
        guest_key = guest_key(socket.assigns[:guest_id])
        participant = participant_for(event, user, guest_key)
        participants = Events.list_participants(event)
        spin = Rooms.snapshot(event.id)
        winners = Events.list_winners(event, 5)
        join_url = EventLinks.join_url(socket, event.code)

        {:ok,
         assign(socket,
           page_title: event.title,
           event: event,
           user: user,
           guest_key: guest_key,
           is_host: user && user.id == event.host_id,
           participant: participant,
           participants: participants,
           count: length(participants),
           spin: spin,
           wheel_names: wheel_names(spin, participants),
           winners: winners,
           latest_winner: List.first(winners),
           join_url: join_url,
           winner: nil,
           renaming: false,
           join_form:
             to_form(%{"display_name" => (user && user.username) || ""}, as: "participant"),
           rename_form:
             to_form(%{"display_name" => (participant && participant.display_name) || ""},
               as: "participant"
             )
         )}
    end
  end

  def handle_info({:spin_started, spin}, socket) do
    {:noreply, assign(socket, spin: spin, wheel_names: spin.names, winner: nil)}
  end

  def handle_info({:spin_finished, _spin, winner}, socket) do
    event = socket.assigns.event
    participants = Events.list_participants(event)
    winners = Events.list_winners(event, 5)

    participant =
      participant_for(event, socket.assigns.user, socket.assigns.guest_key)

    {:noreply,
     assign(socket,
       spin: nil,
       winner: winner,
       participant: participant,
       participants: participants,
       count: length(participants),
       wheel_names: Enum.map(participants, & &1.display_name),
       winners: winners,
       latest_winner: List.first(winners)
     )}
  end

  def handle_info({:participants_changed, _event_id}, socket) do
    event = socket.assigns.event
    participants = Events.list_participants(event)

    participant =
      participant_for(event, socket.assigns.user, socket.assigns.guest_key)

    removed = not is_nil(socket.assigns.participant) and is_nil(participant)

    socket =
      socket
      |> assign(
        participants: participants,
        count: length(participants),
        participant: participant,
        wheel_names: wheel_names(socket.assigns.spin, participants)
      )
      |> maybe_flash_removed(removed)

    {:noreply, socket}
  end

  def handle_info({:event_updated, event}, socket) do
    if event.id == socket.assigns.event.id do
      renaming = socket.assigns.renaming && event.allow_rename
      {:noreply, assign(socket, event: event, renaming: renaming)}
    else
      {:noreply, socket}
    end
  end

  def handle_info(:event_deleted, socket) do
    {:noreply,
     socket
     |> put_flash(:info, "The host closed this event.")
     |> push_navigate(to: ~p"/")}
  end

  def handle_event("join", %{"participant" => %{"display_name" => name}}, socket) do
    identity = socket.assigns.user || socket.assigns.guest_key

    if is_nil(identity) do
      {:noreply,
       put_flash(socket, :error, "Your session expired. Reload the page and try again.")}
    else
      case Events.join_event(socket.assigns.event, identity, %{display_name: name}) do
        {:ok, participant} ->
          participants = Events.list_participants(socket.assigns.event)

          {:noreply,
           socket
           |> assign(
             participant: participant,
             participants: participants,
             count: length(participants),
             wheel_names: wheel_names(socket.assigns.spin, participants)
           )
           |> put_flash(:info, "You are in the wheel.")}

        {:error, :closed} ->
          {:noreply, put_flash(socket, :error, "Registration is closed.")}

        {:error, :name_taken} ->
          {:noreply, join_error(socket, name, "That name is already in the wheel.")}

        {:error, :host} ->
          {:noreply, put_flash(socket, :error, "Hosts cannot join their own wheel.")}

        {:error, :already_joined} ->
          {:noreply, put_flash(socket, :info, "You are already in the wheel.")}

        {:error, :invalid_identity} ->
          {:noreply, put_flash(socket, :error, "Reload the page and try again.")}

        {:error, %Ecto.Changeset{} = changeset} ->
          {:noreply, assign(socket, join_form: to_form(changeset))}
      end
    end
  end

  def handle_event("start_rename", _params, socket) do
    participant = socket.assigns.participant
    form = to_form(%{"display_name" => participant.display_name}, as: "participant")
    {:noreply, assign(socket, renaming: true, rename_form: form)}
  end

  def handle_event("cancel_rename", _params, socket) do
    {:noreply, assign(socket, renaming: false)}
  end

  def handle_event("rename", %{"participant" => %{"display_name" => name}}, socket) do
    event = socket.assigns.event

    cond do
      not event.allow_rename ->
        {:noreply, put_flash(socket, :error, "Renaming is closed.")}

      is_nil(socket.assigns.participant) ->
        {:noreply, put_flash(socket, :error, "You are not in the wheel.")}

      true ->
        case Events.rename_participant(event, socket.assigns.participant, %{display_name: name}) do
          {:ok, participant} ->
            participants = Events.list_participants(event)

            {:noreply,
             assign(socket,
               participant: participant,
               renaming: false,
               participants: participants,
               count: length(participants),
               wheel_names: wheel_names(socket.assigns.spin, participants)
             )}

          {:error, :name_taken} ->
            {:noreply, rename_error(socket, name, "That name is already in the wheel.")}

          {:error, %Ecto.Changeset{} = changeset} ->
            {:noreply, assign(socket, rename_form: to_form(changeset))}
        end
    end
  end

  def handle_event("leave", _params, socket) do
    case socket.assigns.participant do
      nil ->
        {:noreply, socket}

      participant ->
        case Events.leave_event(socket.assigns.event, participant) do
          {:ok, _deleted} ->
            participants = Events.list_participants(socket.assigns.event)

            {:noreply,
             assign(socket,
               participant: nil,
               renaming: false,
               participants: participants,
               count: length(participants),
               wheel_names: wheel_names(socket.assigns.spin, participants)
             )}

          {:error, _changeset} ->
            {:noreply, put_flash(socket, :error, "Could not leave the wheel.")}
        end
    end
  end

  def handle_event("close_winner", _params, socket) do
    {:noreply, assign(socket, winner: nil)}
  end

  def render(assigns) do
    ~H"""
    <div class="page">
      <div class="page-head">
        <div>
          <div class="mb-3 flex flex-wrap items-center gap-3">
            <.link href={~p"/"} class="nav-link px-0">Home</.link>
            <span class="event-code">{@event.code}</span>
          </div>
          <h1 class="display-title page-title">{@event.title}</h1>
          <p :if={@event.description}>{@event.description}</p>
        </div>
        <div class="event-meta">
          <span>{player_count(@count)}</span>
        </div>
      </div>

      <div class="event-layout">
        <div class="wheel-column">
          <.wheel
            names={@wheel_names}
            spin={@spin}
            count={@count}
            size="lg"
            id={"join-wheel-#{@event.id}"}
          />
          <p class="caption">
            <%= cond do %>
              <% @spin -> %>
                Spinning now...
              <% @latest_winner -> %>
                Last winner: {@latest_winner.display_name}
              <% true -> %>
                Waiting for the host to spin.
            <% end %>
          </p>
        </div>

        <div class="side-column">
          <section :if={@is_host} class="panel">
            <p class="eyebrow">Host</p>
            <h2 class="panel-title text-2xl">This is your wheel</h2>
            <p class="muted mt-2 text-sm">
              Open the host panel to spin, manage players and change settings.
            </p>
            <.link href={~p"/events/#{@event.id}"} class="btn btn-primary mt-5">
              Open host panel
            </.link>
          </section>

          <section :if={@participant && !@is_host} class="panel">
            <p class="eyebrow">You are in</p>
            <div class="joined-head">
              <.avatar name={@participant.display_name} class="avatar-lg" />
              <div>
                <p class="joined-name">{@participant.display_name}</p>
                <p class="muted mt-1 text-xs">
                  #{participant_position(@participants, @participant)} of {player_count(@count)} ·
                  waiting for the host
                </p>
              </div>
            </div>

            <div :if={!@renaming} class="mt-5 flex flex-wrap items-center gap-2">
              <button
                :if={@event.allow_rename}
                class="btn btn-ghost btn-sm"
                type="button"
                phx-click="start_rename"
              >
                Change name
              </button>
              <button
                id="share-wheel"
                class="btn btn-ghost btn-sm"
                type="button"
                phx-hook="Copy"
                data-copy={@join_url}
              >
                Share
              </button>
              <button
                class="text-btn danger-link mt-1"
                type="button"
                phx-click="leave"
                data-confirm="Leave the wheel?"
              >
                Leave
              </button>
            </div>

            <.form
              :if={@renaming}
              for={@rename_form}
              id="rename-form"
              phx-submit="rename"
              class="form-stack mt-5"
            >
              <.input
                field={@rename_form[:display_name]}
                label="New display name"
                maxlength="16"
                required
              />
              <p class="field-hint">3-16 characters: letters, numbers or underscores.</p>
              <div class="flex gap-2">
                <.button class="btn btn-primary" phx-disable-with="Saving...">Save</.button>
                <button class="btn btn-ghost" type="button" phx-click="cancel_rename">Cancel</button>
              </div>
            </.form>
          </section>

          <section
            :if={@participant == nil && !@is_host && @event.registration_open}
            class="panel"
          >
            <p class="eyebrow">{if @user, do: "Join the wheel", else: "Join as a guest"}</p>
            <h2 class="panel-title text-2xl">Take a spot</h2>
            <p class="muted mt-2 text-sm">
              {if @user,
                do: "Use your Minecraft nickname or any 3-16 character name.",
                else: "No account needed. Pick a name and you are in the wheel."}
            </p>
            <.form for={@join_form} id="join-form" phx-submit="join" class="form-stack mt-5">
              <.input
                field={@join_form[:display_name]}
                label="Display name"
                maxlength="16"
                autocomplete="off"
                required
              />
              <p class="field-hint">3-16 characters: letters, numbers or underscores.</p>
              <.button class="btn btn-primary" phx-disable-with="Joining...">Join the wheel</.button>
            </.form>
            <p :if={!@user} class="muted mt-3 text-xs">
              Playing as a guest.
              <.link
                href={~p"/users/log-in?#{[return_to: "/w/#{@event.code}"]}"}
                class="font-semibold text-primary hover:underline"
              >
                Log in
              </.link>
              to keep your win history.
            </p>
          </section>

          <section
            :if={@participant == nil && !@is_host && !@event.registration_open}
            class="panel closed-card"
          >
            <p class="eyebrow">Registration closed</p>
            <h2 class="panel-title text-2xl">The host stopped accepting players</h2>
            <p class="muted mt-2 text-sm">
              Stay around to watch the spin. The result appears on this screen too.
            </p>
          </section>

          <.participants_panel
            participants={@participants}
            current_user_id={@user && @user.id}
            current_participant_id={@participant && @participant.id}
          />

          <section :if={@winners != []} class="panel">
            <div class="panel-head">
              <h2>Winner history</h2>
            </div>
            <ul class="winner-history">
              <li :for={winner <- @winners}>
                <span>{winner.display_name}</span>
                <time>{Calendar.strftime(winner.spun_at, "%d %b, %H:%M")}</time>
              </li>
            </ul>
          </section>
        </div>
      </div>
    </div>

    <.winner_overlay winner={@winner} close_event="close_winner" />
    """
  end

  defp participant_position(participants, participant) do
    case Enum.find_index(participants, &(&1.id == participant.id)) do
      nil -> 0
      index -> index + 1
    end
  end

  defp current_user(socket) do
    case socket.assigns.current_scope do
      %{user: %{} = user} -> user
      _other -> nil
    end
  end

  defp participant_for(event, user, guest_key) do
    cond do
      user -> Events.get_participant(event, user.id)
      guest_key -> Events.get_guest_participant(event, guest_key)
      true -> nil
    end
  end

  defp guest_key(nil), do: nil

  defp guest_key(guest_id) do
    :crypto.hash(:sha256, "guest:" <> guest_id) |> Base.encode16(case: :lower)
  end

  defp wheel_names(spin, _participants) when is_map(spin), do: spin.names
  defp wheel_names(_spin, participants), do: Enum.map(participants, & &1.display_name)

  defp join_error(socket, name, message) do
    form = to_form(%{"display_name" => name}, as: "participant")
    socket |> assign(join_form: form) |> put_flash(:error, message)
  end

  defp rename_error(socket, name, message) do
    form = to_form(%{"display_name" => name}, as: "participant")
    socket |> assign(rename_form: form) |> put_flash(:error, message)
  end

  defp maybe_flash_removed(socket, true) do
    socket
    |> assign(renaming: false)
    |> put_flash(:error, "You were removed from the wheel.")
  end

  defp maybe_flash_removed(socket, false), do: socket
end
