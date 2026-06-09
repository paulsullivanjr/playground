use "postgres"
use "cli"
use lori = "lori"

class val DbConfig
  """
  Connection settings, read from environment variables with sensible local
  defaults. Mirrors the `ServerInfo` pattern in the postgres library's
  examples/crud example.
  """
  let host: String
  let port: String
  let user: String
  let password: String
  let database: String

  new val create(vars: (Array[String] val | None)) =>
    let e = EnvVars(vars)
    host = try e("POSTGRES_HOST")? else "127.0.0.1" end
    port = try e("POSTGRES_PORT")? else "5432" end
    user = try e("POSTGRES_USERNAME")? else "postgres" end
    password = try e("POSTGRES_PASSWORD")? else "postgres" end
    database = try e("POSTGRES_DATABASE")? else "postgres" end

actor Db is (SessionStatusNotify & ResultReceiver)
  """
  Owns the connection to PostgreSQL.

  The Session is asynchronous — we learn we're ready via the
  `pg_session_authenticated` callback (part of the SessionStatusNotify
  interface), not from the constructor returning. Query results likewise
  arrive via `pg_query_result` / `pg_query_failed` (the ResultReceiver
  interface), not as a return value.
  """
  let _out: OutStream
  var _session: (Session | None) = None

  new create(auth: lori.TCPConnectAuth, config: DbConfig, out: OutStream) =>
    _out = out
    // AllowAnyAuth so we connect whether the local server uses trust, md5,
    // or scram. The library defaults to AuthRequireSCRAM, which would reject
    // a typical local Postgres.app configured for trust/md5.
    _session = Session(
      ServerConnectInfo(auth, config.host, config.port
        where auth_requirement' = AllowAnyAuth),
      DatabaseConnectInfo(config.user, config.password, config.database),
      this)

  be pg_session_authenticated(session: Session) =>
    _out.print("DB authenticated")
    // Now that we're connected, make sure our table exists.
    session.execute(
      SimpleQuery(
        """
        CREATE TABLE IF NOT EXISTS greetings (
          name VARCHAR(50) NOT NULL
        )
        """),
      this)

  be pg_session_connection_failed(session: Session,
    reason: ConnectionFailureReason)
  =>
    _out.print("DB connection failed")

  be pg_query_result(session: Session, result: Result) =>
    _out.print("Table ready")

  be pg_query_failed(session: Session, query: Query,
    failure: (ErrorResponseMessage | ClientQueryError))
  =>
    match failure
    | let e: ErrorResponseMessage =>
      _out.print("Query failed: [" + e.severity + "] " + e.code + ": "
        + e.message)
    | let e: ClientQueryError =>
      _out.print("Query failed: client error")
    end
