defmodule Spin.Events do
  import Ecto.Query

  alias Spin.Repo
  alias Spin.Accounts.User
  alias Spin.Events.{Event, Participant, Winner}

  @topic_prefix "event:"

  def subscribe(event_id) do
    Phoenix.PubSub.subscribe(Spin.PubSub, topic(event_id))
  end

  def broadcast(event_id, message) do
    Phoenix.PubSub.broadcast(Spin.PubSub, topic(event_id), message)
  end

  def list_hosted_events(host_id) do
    Event
    |> where([event], event.host_id == ^host_id)
    |> order_by([event], desc: event.inserted_at)
    |> preload(:participants)
    |> Repo.all()
  end

  def get_event(id), do: Repo.get(Event, id)

  def user_stats(user_id) do
    hosted =
      Repo.aggregate(from(event in Event, where: event.host_id == ^user_id), :count)

    joined =
      Repo.aggregate(
        from(participant in Participant, where: participant.user_id == ^user_id),
        :count
      )

    wins =
      Repo.one(
        from(winner in Winner,
          join: participant in assoc(winner, :participant),
          where: participant.user_id == ^user_id,
          select: count(winner.id)
        )
      )

    %{hosted: hosted, joined: joined, wins: wins}
  end

  def list_joined_events(user_id) do
    Participant
    |> join(:inner, [participant], event in assoc(participant, :event))
    |> where([participant], participant.user_id == ^user_id)
    |> order_by([participant], desc: participant.joined_at)
    |> preload([_participant, event], event: [:participants])
    |> Repo.all()
    |> Enum.map(& &1.event)
  end

  def get_hosted_event(host_id, id) do
    Event
    |> where([event], event.id == ^id and event.host_id == ^host_id)
    |> Repo.one()
  end

  def get_event_by_code(code) when is_binary(code) do
    Repo.get_by(Event, code: normalize_code(code))
  end

  def get_event_by_code(_code), do: nil

  def normalize_code(code) do
    code
    |> String.trim()
    |> String.upcase()
  end

  def create_event(host, attrs) do
    create_event_with_code(host, attrs, 5)
  end

  def change_event(%Event{} = event, attrs \\ %{}) do
    Event.create_changeset(event, attrs)
  end

  defp create_event_with_code(host, attrs, attempts) do
    changeset =
      %Event{host_id: host.id}
      |> Event.create_changeset(attrs)
      |> Ecto.Changeset.put_change(:code, Event.generate_code())

    case Repo.insert(changeset) do
      {:ok, event} ->
        {:ok, event}

      {:error, changeset} when attempts > 1 ->
        if Keyword.has_key?(changeset.errors, :code) do
          create_event_with_code(host, attrs, attempts - 1)
        else
          {:error, changeset}
        end

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  def update_event(event, attrs) do
    case event |> Event.settings_changeset(attrs) |> Repo.update() do
      {:ok, updated} ->
        broadcast(updated.id, {:event_updated, updated})
        {:ok, updated}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  def delete_event(event) do
    case Repo.delete(event) do
      {:ok, deleted} ->
        broadcast(deleted.id, :event_deleted)
        {:ok, deleted}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  def list_participants(%Event{id: event_id}) do
    Participant
    |> where([participant], participant.event_id == ^event_id)
    |> order_by([participant], asc: participant.joined_at, asc: participant.id)
    |> Repo.all()
  end

  def count_participants(%Event{id: event_id}) do
    Repo.aggregate(
      from(participant in Participant, where: participant.event_id == ^event_id),
      :count
    )
  end

  def get_participant(%Event{id: event_id}, user_id) do
    Repo.get_by(Participant, event_id: event_id, user_id: user_id)
  end

  def get_guest_participant(%Event{id: event_id}, guest_key) do
    Repo.get_by(Participant, event_id: event_id, guest_key: guest_key)
  end

  def join_event(%Event{host_id: host_id}, %User{id: user_id}, _attrs) when host_id == user_id do
    {:error, :host}
  end

  def join_event(%Event{registration_open: false}, _identity, _attrs), do: {:error, :closed}

  def join_event(%Event{} = event, %User{id: user_id}, attrs) do
    if get_participant(event, user_id) do
      {:error, :already_joined}
    else
      insert_participant(event, %{user_id: user_id}, attrs)
    end
  end

  def join_event(%Event{} = event, guest_key, attrs) when is_binary(guest_key) do
    if get_guest_participant(event, guest_key) do
      {:error, :already_joined}
    else
      insert_participant(event, %{guest_key: guest_key}, attrs)
    end
  end

  def join_event(_event, _identity, _attrs), do: {:error, :invalid_identity}

  def rename_participant(%Event{allow_rename: false}, _participant, _attrs),
    do: {:error, :rename_closed}

  def rename_participant(%Event{} = event, %Participant{} = participant, attrs) do
    case participant |> Participant.changeset(display_name_attrs(attrs)) |> Repo.update() do
      {:ok, updated} ->
        broadcast(event.id, {:participants_changed, event.id})
        {:ok, updated}

      {:error, changeset} ->
        participant_error(changeset)
    end
  end

  def leave_event(%Event{} = event, participant) do
    case Repo.delete(participant) do
      {:ok, deleted} ->
        broadcast(event.id, {:participants_changed, event.id})
        {:ok, deleted}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  def kick_participant(%Event{} = event, participant_id) do
    case Repo.get_by(Participant, event_id: event.id, id: participant_id) do
      nil ->
        {:error, :not_found}

      participant ->
        leave_event(event, participant)
    end
  end

  def clear_participants(%Event{} = event) do
    {deleted, _} =
      Repo.delete_all(from(participant in Participant, where: participant.event_id == ^event.id))

    broadcast(event.id, {:participants_changed, event.id})
    {:ok, deleted}
  end

  def list_winners(%Event{id: event_id}, limit \\ 10) do
    Winner
    |> where([winner], winner.event_id == ^event_id)
    |> order_by([winner], desc: winner.spun_at)
    |> limit(^limit)
    |> Repo.all()
  end

  def latest_winner(%Event{id: event_id}) do
    Winner
    |> where([winner], winner.event_id == ^event_id)
    |> order_by([winner], desc: winner.spun_at)
    |> limit(1)
    |> Repo.one()
  end

  def latest_winners([]), do: %{}

  def latest_winners(event_ids) do
    Winner
    |> where([winner], winner.event_id in ^event_ids)
    |> distinct([winner], winner.event_id)
    |> order_by([winner], asc: winner.event_id, desc: winner.spun_at)
    |> Repo.all()
    |> Map.new(&{&1.event_id, &1})
  end

  def record_winner(%Event{id: event_id}, attrs) do
    %Winner{event_id: event_id}
    |> Winner.changeset(%{
      participant_id: Map.get(attrs, :participant_id),
      display_name: Map.get(attrs, :display_name),
      spun_at: DateTime.utc_now(:second)
    })
    |> Repo.insert()
  end

  defp insert_participant(event, identity_fields, attrs) do
    %Participant{event_id: event.id, joined_at: DateTime.utc_now(:second)}
    |> struct(identity_fields)
    |> Participant.changeset(display_name_attrs(attrs))
    |> Repo.insert()
    |> handle_participant_result(event.id)
  end

  defp handle_participant_result({:ok, participant}, event_id) do
    broadcast(event_id, {:participants_changed, event_id})
    {:ok, participant}
  end

  defp handle_participant_result({:error, changeset}, _event_id), do: participant_error(changeset)

  defp participant_error(changeset) do
    constraint_names =
      Enum.map(changeset.errors, fn {_field, {_message, metadata}} ->
        metadata[:constraint_name]
      end)

    cond do
      "participants_event_id_display_name_index" in constraint_names -> {:error, :name_taken}
      "participants_event_id_guest_key_index" in constraint_names -> {:error, :already_joined}
      "participants_event_id_user_id_index" in constraint_names -> {:error, :already_joined}
      true -> {:error, changeset}
    end
  end

  defp display_name_attrs(attrs) do
    value = Map.get(attrs, :display_name) || Map.get(attrs, "display_name") || ""
    %{display_name: value |> to_string() |> String.trim()}
  end

  defp topic(event_id), do: @topic_prefix <> to_string(event_id)
end
