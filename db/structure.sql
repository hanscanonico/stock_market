SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: public; Type: SCHEMA; Schema: -; Owner: -
--

-- *not* creating schema, since initdb creates it


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: access_tokens; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.access_tokens (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    name character varying NOT NULL,
    digest character varying NOT NULL,
    last_used_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: access_tokens_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.access_tokens_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: access_tokens_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.access_tokens_id_seq OWNED BY public.access_tokens.id;


--
-- Name: announced_pages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.announced_pages (
    id bigint NOT NULL,
    url character varying NOT NULL,
    changed_on date,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: announced_pages_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.announced_pages_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: announced_pages_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.announced_pages_id_seq OWNED BY public.announced_pages.id;


--
-- Name: ar_internal_metadata; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ar_internal_metadata (
    key character varying NOT NULL,
    value character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: arena_agents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_agents (
    id bigint NOT NULL,
    name character varying NOT NULL,
    slug character varying NOT NULL,
    strategy_key character varying NOT NULL,
    horizon character varying NOT NULL,
    config jsonb DEFAULT '{}'::jsonb NOT NULL,
    user_id bigint,
    active boolean DEFAULT true NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    public boolean DEFAULT false NOT NULL,
    email_trades boolean DEFAULT true NOT NULL,
    trades_emailed_at timestamp(6) without time zone,
    paused_at timestamp(6) without time zone
);


--
-- Name: arena_agents_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_agents_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_agents_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_agents_id_seq OWNED BY public.arena_agents.id;


--
-- Name: arena_backtest_rounds; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_backtest_rounds (
    id bigint NOT NULL,
    arena_backtest_id bigint NOT NULL,
    "position" integer NOT NULL,
    started_on date NOT NULL,
    ends_on date,
    status character varying NOT NULL,
    starting_cash numeric(18,2) NOT NULL,
    final_value numeric(18,2),
    return_pct numeric(12,4),
    fees_paid numeric(18,2) NOT NULL,
    trades_count integer NOT NULL,
    trades jsonb DEFAULT '[]'::jsonb NOT NULL
);


--
-- Name: arena_backtest_rounds_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_backtest_rounds_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_backtest_rounds_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_backtest_rounds_id_seq OWNED BY public.arena_backtest_rounds.id;


--
-- Name: arena_backtests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_backtests (
    id bigint NOT NULL,
    user_id bigint,
    token character varying NOT NULL,
    fingerprint character varying NOT NULL,
    strategy_key character varying NOT NULL,
    horizon character varying NOT NULL,
    config jsonb DEFAULT '{}'::jsonb NOT NULL,
    starts_on date NOT NULL,
    ends_on date NOT NULL,
    data_through date,
    through_latest boolean DEFAULT false NOT NULL,
    status character varying DEFAULT 'queued'::character varying NOT NULL,
    final_value numeric,
    total_return_pct numeric,
    rounds_count integer,
    winning_rounds_count integer,
    best_round_pct numeric,
    worst_round_pct numeric,
    average_round_pct numeric,
    fees_paid numeric,
    equity jsonb DEFAULT '[]'::jsonb NOT NULL,
    benchmark_symbol character varying,
    benchmark jsonb DEFAULT '[]'::jsonb NOT NULL,
    skips jsonb DEFAULT '{}'::jsonb NOT NULL,
    error text,
    started_at timestamp(6) without time zone,
    finished_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    even_split jsonb DEFAULT '[]'::jsonb NOT NULL,
    even_split_size integer,
    late_starts jsonb DEFAULT '[]'::jsonb NOT NULL,
    benchmark_return_pct numeric,
    example_key character varying,
    example_symbol character varying,
    max_drawdown_pct numeric,
    benchmark_max_drawdown_pct numeric,
    origin_id bigint,
    closed_trades_count integer,
    winning_trades_count integer,
    average_win_pct numeric,
    average_loss_pct numeric,
    days_invested_pct numeric,
    random_beaten_pct numeric,
    random_low_value numeric,
    random_median_value numeric,
    random_high_value numeric,
    untouched jsonb DEFAULT '[]'::jsonb NOT NULL,
    late_assets jsonb DEFAULT '[]'::jsonb NOT NULL,
    name character varying,
    traded_symbols character varying,
    rules_key character varying,
    kept_until date,
    kept_for_id bigint,
    same_fall_share_pct numeric,
    same_fall_value numeric,
    CONSTRAINT arena_backtests_owned_or_example CHECK (((user_id IS NOT NULL) OR (example_key IS NOT NULL)))
);


--
-- Name: arena_backtests_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_backtests_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_backtests_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_backtests_id_seq OWNED BY public.arena_backtests.id;


--
-- Name: arena_decisions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_decisions (
    id bigint NOT NULL,
    arena_agent_id bigint NOT NULL,
    as_of date NOT NULL,
    model character varying NOT NULL,
    status character varying NOT NULL,
    picks jsonb DEFAULT '[]'::jsonb NOT NULL,
    rationale text,
    dropped_symbols jsonb DEFAULT '[]'::jsonb NOT NULL,
    input_payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    input_tokens integer,
    output_tokens integer,
    error_message text,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: arena_decisions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_decisions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_decisions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_decisions_id_seq OWNED BY public.arena_decisions.id;


--
-- Name: arena_exit_limit_results; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_exit_limit_results (
    id bigint NOT NULL,
    example_key character varying NOT NULL,
    example_symbol character varying NOT NULL,
    stop_loss integer,
    starts_on date NOT NULL,
    data_through date NOT NULL,
    final_value numeric NOT NULL,
    max_drawdown_pct numeric NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    trailing_stop integer,
    take_profit integer
);


--
-- Name: arena_exit_limit_results_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_exit_limit_results_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_exit_limit_results_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_exit_limit_results_id_seq OWNED BY public.arena_exit_limit_results.id;


--
-- Name: arena_follows; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_follows (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    example_key character varying NOT NULL,
    example_symbol character varying NOT NULL,
    held boolean DEFAULT false NOT NULL,
    seen_through date NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    announced_on date,
    notified_on date
);


--
-- Name: arena_follows_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_follows_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_follows_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_follows_id_seq OWNED BY public.arena_follows.id;


--
-- Name: arena_letters; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_letters (
    id bigint NOT NULL,
    arena_round_id bigint NOT NULL,
    model character varying NOT NULL,
    status character varying NOT NULL,
    facts jsonb DEFAULT '{}'::jsonb NOT NULL,
    reasons_en text,
    reasons_fr text,
    mistakes_en text,
    mistakes_fr text,
    requests integer DEFAULT 0 NOT NULL,
    input_tokens integer DEFAULT 0 NOT NULL,
    output_tokens integer DEFAULT 0 NOT NULL,
    error_message text,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT arena_letters_published_words CHECK ((((status)::text <> 'published'::text) OR ((reasons_en IS NOT NULL) AND (reasons_fr IS NOT NULL) AND (mistakes_en IS NOT NULL) AND (mistakes_fr IS NOT NULL)))),
    CONSTRAINT arena_letters_status CHECK (((status)::text = ANY ((ARRAY['writing'::character varying, 'waiting'::character varying, 'published'::character varying, 'failed'::character varying])::text[])))
);


--
-- Name: arena_letters_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_letters_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_letters_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_letters_id_seq OWNED BY public.arena_letters.id;


--
-- Name: arena_monkey_bands; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_monkey_bands (
    id bigint NOT NULL,
    horizon character varying NOT NULL,
    started_on date NOT NULL,
    ends_on date NOT NULL,
    lines jsonb DEFAULT '{}'::jsonb NOT NULL,
    closed_on date,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: arena_monkey_bands_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_monkey_bands_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_monkey_bands_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_monkey_bands_id_seq OWNED BY public.arena_monkey_bands.id;


--
-- Name: arena_offers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_offers (
    id bigint NOT NULL,
    arena_decision_id bigint NOT NULL,
    asset_id bigint NOT NULL,
    analysts character varying[] DEFAULT '{}'::character varying[] NOT NULL,
    chosen boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: arena_offers_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_offers_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_offers_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_offers_id_seq OWNED BY public.arena_offers.id;


--
-- Name: arena_positions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_positions (
    id bigint NOT NULL,
    arena_round_id bigint NOT NULL,
    asset_id bigint NOT NULL,
    shares numeric(18,8) NOT NULL,
    entry_price numeric NOT NULL,
    entry_date date NOT NULL,
    exit_price numeric,
    exit_date date,
    weight numeric(6,4),
    status character varying DEFAULT 'open'::character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    entry_usd_price numeric(20,10),
    entry_priced_on date,
    restated_from numeric,
    settled_usd_value numeric(18,2)
);


--
-- Name: arena_positions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_positions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_positions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_positions_id_seq OWNED BY public.arena_positions.id;


--
-- Name: arena_rounds; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_rounds (
    id bigint NOT NULL,
    arena_agent_id bigint NOT NULL,
    horizon character varying NOT NULL,
    started_on date NOT NULL,
    ends_on date,
    starting_cash numeric(18,2) DEFAULT 100000.0 NOT NULL,
    cash_balance numeric(18,2),
    final_value numeric(18,2),
    return_pct numeric(12,4),
    fees_paid numeric(18,2) DEFAULT 0.0 NOT NULL,
    trades_count integer DEFAULT 0 NOT NULL,
    rank integer,
    status character varying DEFAULT 'open'::character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    benchmark_return_pct numeric(12,4),
    resting_asset_ids bigint[] DEFAULT '{}'::bigint[] NOT NULL,
    rebalanced_on date,
    monkeys_beaten integer,
    kept_value numeric(18,2),
    CONSTRAINT arena_rounds_monkeys_beaten_range CHECK (((monkeys_beaten >= 0) AND (monkeys_beaten <= 1000)))
);


--
-- Name: arena_rounds_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_rounds_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_rounds_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_rounds_id_seq OWNED BY public.arena_rounds.id;


--
-- Name: arena_setting_results; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_setting_results (
    id bigint NOT NULL,
    example_key character varying NOT NULL,
    example_symbol character varying NOT NULL,
    indicator character varying,
    field character varying,
    value integer,
    step integer,
    starts_on date NOT NULL,
    data_through date NOT NULL,
    final_value numeric NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: arena_setting_results_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_setting_results_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_setting_results_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_setting_results_id_seq OWNED BY public.arena_setting_results.id;


--
-- Name: arena_settings_checks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_settings_checks (
    id bigint NOT NULL,
    arena_backtest_id bigint NOT NULL,
    status character varying DEFAULT 'running'::character varying NOT NULL,
    runs jsonb DEFAULT '[]'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: arena_settings_checks_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_settings_checks_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_settings_checks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_settings_checks_id_seq OWNED BY public.arena_settings_checks.id;


--
-- Name: arena_snapshots; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_snapshots (
    id bigint NOT NULL,
    arena_round_id bigint NOT NULL,
    date date NOT NULL,
    total_value numeric(18,2) NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: arena_snapshots_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_snapshots_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_snapshots_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_snapshots_id_seq OWNED BY public.arena_snapshots.id;


--
-- Name: arena_stock_results; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_stock_results (
    id bigint NOT NULL,
    example_key character varying NOT NULL,
    example_symbol character varying NOT NULL,
    starts_on date NOT NULL,
    data_through date NOT NULL,
    final_value numeric NOT NULL,
    max_drawdown_pct numeric NOT NULL,
    days_invested_pct numeric NOT NULL,
    closed_trades_count integer NOT NULL,
    winning_trades_count integer NOT NULL,
    holding_value numeric NOT NULL,
    holding_max_drawdown_pct numeric NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    month_end_values integer[] DEFAULT '{}'::integer[] NOT NULL,
    holding_month_end_values integer[] DEFAULT '{}'::integer[] NOT NULL,
    same_fall_share_pct numeric,
    same_fall_value numeric
);


--
-- Name: arena_stock_results_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_stock_results_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_stock_results_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_stock_results_id_seq OWNED BY public.arena_stock_results.id;


--
-- Name: arena_trades; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arena_trades (
    id bigint NOT NULL,
    arena_round_id bigint NOT NULL,
    asset_id bigint NOT NULL,
    side character varying NOT NULL,
    shares numeric(18,8) NOT NULL,
    price numeric NOT NULL,
    fee numeric(18,2) NOT NULL,
    cash_delta numeric(18,2) NOT NULL,
    executed_on date NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: arena_trades_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.arena_trades_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: arena_trades_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.arena_trades_id_seq OWNED BY public.arena_trades.id;


--
-- Name: asset_description_batches; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.asset_description_batches (
    id bigint NOT NULL,
    anthropic_batch_id character varying NOT NULL,
    status character varying,
    request_count integer,
    custom_ids character varying[] DEFAULT '{}'::character varying[] NOT NULL,
    succeeded_count integer DEFAULT 0 NOT NULL,
    failed_count integer DEFAULT 0 NOT NULL,
    submitted_at timestamp(6) without time zone,
    imported_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: asset_description_batches_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.asset_description_batches_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: asset_description_batches_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.asset_description_batches_id_seq OWNED BY public.asset_description_batches.id;


--
-- Name: asset_descriptions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.asset_descriptions (
    id bigint NOT NULL,
    asset_id bigint NOT NULL,
    locale character varying NOT NULL,
    body text NOT NULL,
    model character varying,
    generated_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: asset_descriptions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.asset_descriptions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: asset_descriptions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.asset_descriptions_id_seq OWNED BY public.asset_descriptions.id;


--
-- Name: asset_peers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.asset_peers (
    id bigint NOT NULL,
    asset_id bigint NOT NULL,
    peer_id bigint NOT NULL,
    correlation double precision NOT NULL,
    since date NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: asset_peers_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.asset_peers_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: asset_peers_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.asset_peers_id_seq OWNED BY public.asset_peers.id;


--
-- Name: asset_sync_attempts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.asset_sync_attempts (
    id bigint NOT NULL,
    asset_sync_run_id bigint,
    asset_id bigint,
    symbol character varying NOT NULL,
    category character varying,
    status character varying NOT NULL,
    attempt_number integer DEFAULT 1 NOT NULL,
    data_through date,
    error_class character varying,
    error_message text,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    price_source character varying
);


--
-- Name: asset_sync_attempts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.asset_sync_attempts_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: asset_sync_attempts_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.asset_sync_attempts_id_seq OWNED BY public.asset_sync_attempts.id;


--
-- Name: asset_sync_runs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.asset_sync_runs (
    id bigint NOT NULL,
    source character varying DEFAULT 'schedule'::character varying NOT NULL,
    category character varying,
    only_synced boolean DEFAULT false NOT NULL,
    status character varying DEFAULT 'running'::character varying NOT NULL,
    total_count integer DEFAULT 0 NOT NULL,
    succeeded_count integer DEFAULT 0 NOT NULL,
    failed_count integer DEFAULT 0 NOT NULL,
    finished_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: asset_sync_runs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.asset_sync_runs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: asset_sync_runs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.asset_sync_runs_id_seq OWNED BY public.asset_sync_runs.id;


--
-- Name: asset_values; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.asset_values (
    id bigint NOT NULL,
    date date NOT NULL,
    open numeric NOT NULL,
    high numeric NOT NULL,
    low numeric NOT NULL,
    close numeric NOT NULL,
    volume bigint NOT NULL,
    dividends numeric(10,4),
    stock_splits numeric(10,4),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    asset_id bigint NOT NULL
);


--
-- Name: asset_values_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.asset_values_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: asset_values_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.asset_values_id_seq OWNED BY public.asset_values.id;


--
-- Name: assets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.assets (
    id bigint NOT NULL,
    assetable_type character varying NOT NULL,
    assetable_id bigint NOT NULL,
    symbol character varying NOT NULL,
    name character varying NOT NULL,
    description text,
    custom_name character varying,
    currency character varying,
    asset_values_count integer DEFAULT 0 NOT NULL,
    last_synced_at timestamp(6) without time zone,
    current_price numeric,
    current_price_date date,
    daily_change_percent numeric(10,2),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: assets_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.assets_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: assets_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.assets_id_seq OWNED BY public.assets.id;


--
-- Name: assistant_usages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.assistant_usages (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    used_on date NOT NULL,
    calls integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: assistant_usages_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.assistant_usages_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: assistant_usages_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.assistant_usages_id_seq OWNED BY public.assistant_usages.id;


--
-- Name: commodities; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.commodities (
    id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: commodities_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.commodities_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: commodities_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.commodities_id_seq OWNED BY public.commodities.id;


--
-- Name: consent_tallies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.consent_tallies (
    id bigint NOT NULL,
    day date NOT NULL,
    choice character varying NOT NULL,
    count integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: consent_tallies_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.consent_tallies_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: consent_tallies_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.consent_tallies_id_seq OWNED BY public.consent_tallies.id;


--
-- Name: consumer_prices; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.consumer_prices (
    id bigint NOT NULL,
    series_id character varying NOT NULL,
    month date NOT NULL,
    level numeric(10,3),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: consumer_prices_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.consumer_prices_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: consumer_prices_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.consumer_prices_id_seq OWNED BY public.consumer_prices.id;


--
-- Name: contest_players; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.contest_players (
    id bigint NOT NULL,
    contest_id bigint NOT NULL,
    nickname character varying NOT NULL,
    asset_ids bigint[] NOT NULL,
    link_secret character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT contest_players_five_picks CHECK ((cardinality(asset_ids) = 5)),
    CONSTRAINT contest_players_nickname_length CHECK ((char_length((nickname)::text) <= 20))
);


--
-- Name: contest_players_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.contest_players_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: contest_players_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.contest_players_id_seq OWNED BY public.contest_players.id;


--
-- Name: contests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.contests (
    id bigint NOT NULL,
    name character varying NOT NULL,
    months integer NOT NULL,
    starts_on date NOT NULL,
    ends_on date NOT NULL,
    locale character varying DEFAULT 'en'::character varying NOT NULL,
    join_secret character varying NOT NULL,
    organiser_secret character varying NOT NULL,
    monkey_asset_ids bigint[],
    claude_asset_ids bigint[],
    next_contest_id bigint,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT contests_dates_check CHECK ((ends_on > starts_on)),
    CONSTRAINT contests_locale_check CHECK (((locale)::text = ANY ((ARRAY['en'::character varying, 'fr'::character varying])::text[]))),
    CONSTRAINT contests_months_check CHECK ((months = ANY (ARRAY[1, 3, 12]))),
    CONSTRAINT contests_name_length CHECK ((char_length((name)::text) <= 40))
);


--
-- Name: contests_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.contests_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: contests_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.contests_id_seq OWNED BY public.contests.id;


--
-- Name: cross_email_mailboxes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cross_email_mailboxes (
    id bigint NOT NULL,
    digest character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: cross_email_mailboxes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cross_email_mailboxes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cross_email_mailboxes_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cross_email_mailboxes_id_seq OWNED BY public.cross_email_mailboxes.id;


--
-- Name: cross_email_tallies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cross_email_tallies (
    id bigint NOT NULL,
    day date NOT NULL,
    event character varying NOT NULL,
    count integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: cross_email_tallies_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cross_email_tallies_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cross_email_tallies_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cross_email_tallies_id_seq OWNED BY public.cross_email_tallies.id;


--
-- Name: cross_emails; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cross_emails (
    id bigint NOT NULL,
    email character varying NOT NULL,
    asset_id bigint NOT NULL,
    golden boolean DEFAULT false NOT NULL,
    after_date date NOT NULL,
    locale character varying NOT NULL,
    confirmed_at timestamp(6) without time zone,
    renewal_token text,
    refusals integer DEFAULT 0 NOT NULL,
    first_refused_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: cross_emails_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cross_emails_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cross_emails_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cross_emails_id_seq OWNED BY public.cross_emails.id;


--
-- Name: cryptos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cryptos (
    id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: cryptos_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cryptos_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cryptos_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cryptos_id_seq OWNED BY public.cryptos.id;


--
-- Name: database_backups; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.database_backups (
    id bigint NOT NULL,
    name character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    copied_at timestamp(6) without time zone
);


--
-- Name: database_backups_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.database_backups_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: database_backups_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.database_backups_id_seq OWNED BY public.database_backups.id;


--
-- Name: etfs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.etfs (
    id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: etfs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.etfs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: etfs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.etfs_id_seq OWNED BY public.etfs.id;


--
-- Name: flipper_features; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flipper_features (
    id bigint NOT NULL,
    key character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: flipper_features_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.flipper_features_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: flipper_features_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.flipper_features_id_seq OWNED BY public.flipper_features.id;


--
-- Name: flipper_gates; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flipper_gates (
    id bigint NOT NULL,
    feature_key character varying NOT NULL,
    key character varying NOT NULL,
    value text,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: flipper_gates_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.flipper_gates_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: flipper_gates_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.flipper_gates_id_seq OWNED BY public.flipper_gates.id;


--
-- Name: foreign_exchanges; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.foreign_exchanges (
    id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    base_currency character varying,
    quote_currency character varying
);


--
-- Name: foreign_exchanges_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.foreign_exchanges_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: foreign_exchanges_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.foreign_exchanges_id_seq OWNED BY public.foreign_exchanges.id;


--
-- Name: indexes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.indexes (
    id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: indexes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.indexes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: indexes_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.indexes_id_seq OWNED BY public.indexes.id;


--
-- Name: indicator_alerts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.indicator_alerts (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    asset_id bigint NOT NULL,
    indicator_kind character varying NOT NULL,
    period integer,
    params jsonb DEFAULT '{}'::jsonb,
    output character varying NOT NULL,
    comparator character varying NOT NULL,
    threshold numeric(20,8),
    compare_kind character varying,
    compare_period integer,
    compare_output character varying,
    active boolean DEFAULT true NOT NULL,
    repeat boolean DEFAULT true NOT NULL,
    last_triggered_at timestamp(6) without time zone,
    last_value numeric(20,8),
    cooldown_hours integer DEFAULT 24 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    last_triggered_bar_on date,
    during_session boolean DEFAULT false NOT NULL,
    paused_by_plan boolean DEFAULT false NOT NULL,
    CONSTRAINT indicator_alerts_paused_by_plan_are_off CHECK ((NOT (active AND paused_by_plan)))
);


--
-- Name: indicator_alerts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.indicator_alerts_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: indicator_alerts_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.indicator_alerts_id_seq OWNED BY public.indicator_alerts.id;


--
-- Name: indicator_snapshots; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.indicator_snapshots (
    id bigint NOT NULL,
    asset_id bigint NOT NULL,
    date date NOT NULL,
    kind character varying NOT NULL,
    period integer,
    params_digest character varying DEFAULT ''::character varying NOT NULL,
    output character varying NOT NULL,
    spec_key character varying NOT NULL,
    value numeric(20,8),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: indicator_snapshots_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.indicator_snapshots_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: indicator_snapshots_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.indicator_snapshots_id_seq OWNED BY public.indicator_snapshots.id;


--
-- Name: interest_rates; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.interest_rates (
    id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: interest_rates_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.interest_rates_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: interest_rates_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.interest_rates_id_seq OWNED BY public.interest_rates.id;


--
-- Name: letter_mailboxes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.letter_mailboxes (
    id bigint NOT NULL,
    digest character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: letter_mailboxes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.letter_mailboxes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: letter_mailboxes_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.letter_mailboxes_id_seq OWNED BY public.letter_mailboxes.id;


--
-- Name: letter_tallies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.letter_tallies (
    id bigint NOT NULL,
    day date NOT NULL,
    event character varying NOT NULL,
    count integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: letter_tallies_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.letter_tallies_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: letter_tallies_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.letter_tallies_id_seq OWNED BY public.letter_tallies.id;


--
-- Name: letters; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.letters (
    id bigint NOT NULL,
    email character varying NOT NULL,
    body text NOT NULL,
    fall integer NOT NULL,
    locale character varying NOT NULL,
    written_on date NOT NULL,
    after_date date,
    confirmed_at timestamp(6) without time zone,
    reminded_at timestamp(6) without time zone,
    link_secret character varying NOT NULL,
    attempted_at timestamp(6) without time zone,
    held_at timestamp(6) without time zone,
    refusals integer DEFAULT 0 NOT NULL,
    first_refused_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT letters_fall_check CHECK ((fall = ANY (ARRAY[10, 20])))
);


--
-- Name: letters_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.letters_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: letters_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.letters_id_seq OWNED BY public.letters.id;


--
-- Name: notable_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notable_events (
    id bigint NOT NULL,
    kind character varying NOT NULL,
    subject character varying NOT NULL,
    variant character varying NOT NULL,
    occurred_on date NOT NULL,
    facts jsonb DEFAULT '{}'::jsonb NOT NULL,
    emailed_on date,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: notable_events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.notable_events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: notable_events_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.notable_events_id_seq OWNED BY public.notable_events.id;


--
-- Name: oauth_access_grants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.oauth_access_grants (
    id bigint NOT NULL,
    resource_owner_id bigint NOT NULL,
    application_id bigint NOT NULL,
    access_token_id bigint,
    token character varying NOT NULL,
    expires_in integer NOT NULL,
    redirect_uri text NOT NULL,
    scopes character varying DEFAULT ''::character varying NOT NULL,
    resource text,
    code_challenge character varying,
    code_challenge_method character varying,
    created_at timestamp(6) without time zone NOT NULL,
    revoked_at timestamp(6) without time zone
);


--
-- Name: oauth_access_grants_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.oauth_access_grants_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: oauth_access_grants_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.oauth_access_grants_id_seq OWNED BY public.oauth_access_grants.id;


--
-- Name: oauth_access_tokens; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.oauth_access_tokens (
    id bigint NOT NULL,
    resource_owner_id bigint,
    application_id bigint NOT NULL,
    token character varying NOT NULL,
    refresh_token character varying,
    expires_in integer,
    scopes character varying,
    resource text,
    created_at timestamp(6) without time zone NOT NULL,
    revoked_at timestamp(6) without time zone,
    previous_refresh_token character varying DEFAULT ''::character varying NOT NULL
);


--
-- Name: oauth_access_tokens_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.oauth_access_tokens_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: oauth_access_tokens_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.oauth_access_tokens_id_seq OWNED BY public.oauth_access_tokens.id;


--
-- Name: oauth_applications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.oauth_applications (
    id bigint NOT NULL,
    name character varying NOT NULL,
    uid character varying NOT NULL,
    secret character varying,
    redirect_uri text NOT NULL,
    scopes character varying DEFAULT ''::character varying NOT NULL,
    confidential boolean DEFAULT true NOT NULL,
    client_id_metadata_materialized_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: oauth_applications_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.oauth_applications_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: oauth_applications_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.oauth_applications_id_seq OWNED BY public.oauth_applications.id;


--
-- Name: outbox_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.outbox_events (
    id bigint NOT NULL,
    event_type character varying NOT NULL,
    aggregate_type character varying NOT NULL,
    aggregate_id bigint NOT NULL,
    payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    processed_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: outbox_events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.outbox_events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: outbox_events_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.outbox_events_id_seq OWNED BY public.outbox_events.id;


--
-- Name: price_alerts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.price_alerts (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    asset_id bigint NOT NULL,
    direction character varying NOT NULL,
    price numeric(20,8) NOT NULL,
    active boolean DEFAULT true NOT NULL,
    armed_at timestamp(6) without time zone NOT NULL,
    scale_on date NOT NULL,
    closes_from date NOT NULL,
    reached_price numeric(20,8),
    reached_on date,
    reached_at timestamp(6) without time zone,
    reached_zone character varying,
    notified_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    range_short_on date,
    price_at_check numeric(20,8),
    paused_by_plan boolean DEFAULT false NOT NULL,
    CONSTRAINT price_alerts_paused_by_plan_are_off CHECK ((NOT (active AND paused_by_plan)))
);


--
-- Name: price_alerts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.price_alerts_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: price_alerts_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.price_alerts_id_seq OWNED BY public.price_alerts.id;


--
-- Name: push_subscriptions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.push_subscriptions (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    endpoint character varying NOT NULL,
    p256dh character varying NOT NULL,
    auth character varying NOT NULL,
    server_key character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: push_subscriptions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.push_subscriptions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: push_subscriptions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.push_subscriptions_id_seq OWNED BY public.push_subscriptions.id;


--
-- Name: saved_screener_matches; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.saved_screener_matches (
    id bigint NOT NULL,
    saved_screener_id bigint NOT NULL,
    asset_id bigint NOT NULL,
    first_matched_on date NOT NULL,
    last_matched_on date NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: saved_screener_matches_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.saved_screener_matches_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: saved_screener_matches_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.saved_screener_matches_id_seq OWNED BY public.saved_screener_matches.id;


--
-- Name: saved_screeners; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.saved_screeners (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    name character varying NOT NULL,
    category character varying DEFAULT 'all'::character varying NOT NULL,
    indicator_kind character varying NOT NULL,
    period integer,
    params jsonb DEFAULT '{}'::jsonb NOT NULL,
    output character varying NOT NULL,
    comparator character varying NOT NULL,
    threshold numeric(20,8),
    compare_kind character varying,
    compare_period integer,
    compare_output character varying,
    notify boolean DEFAULT true NOT NULL,
    active boolean DEFAULT true NOT NULL,
    last_run_at timestamp(6) without time zone,
    last_match_count integer,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    last_matched_asset_ids bigint[]
);


--
-- Name: saved_screeners_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.saved_screeners_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: saved_screeners_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.saved_screeners_id_seq OWNED BY public.saved_screeners.id;


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
);


--
-- Name: screener_usages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.screener_usages (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    scan_date date NOT NULL,
    fingerprint character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: screener_usages_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.screener_usages_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: screener_usages_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.screener_usages_id_seq OWNED BY public.screener_usages.id;


--
-- Name: share_pictures; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.share_pictures (
    id bigint NOT NULL,
    kind character varying NOT NULL,
    subject character varying NOT NULL,
    locale character varying NOT NULL,
    version character varying,
    png bytea,
    failed_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: share_pictures_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.share_pictures_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: share_pictures_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.share_pictures_id_seq OWNED BY public.share_pictures.id;


--
-- Name: stocks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stocks (
    id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: stocks_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.stocks_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: stocks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.stocks_id_seq OWNED BY public.stocks.id;


--
-- Name: stripe_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stripe_events (
    id bigint NOT NULL,
    stripe_event_id character varying NOT NULL,
    event_type character varying NOT NULL,
    event_created_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: stripe_events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.stripe_events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: stripe_events_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.stripe_events_id_seq OWNED BY public.stripe_events.id;


--
-- Name: user_chart_preferences; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_chart_preferences (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    asset_id bigint,
    enabled_indicators jsonb DEFAULT '[]'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: user_chart_preferences_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.user_chart_preferences_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: user_chart_preferences_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.user_chart_preferences_id_seq OWNED BY public.user_chart_preferences.id;


--
-- Name: user_layout_preferences; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_layout_preferences (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    block_order character varying[] DEFAULT '{}'::character varying[] NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: user_layout_preferences_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.user_layout_preferences_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: user_layout_preferences_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.user_layout_preferences_id_seq OWNED BY public.user_layout_preferences.id;


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id bigint NOT NULL,
    email character varying DEFAULT ''::character varying NOT NULL,
    encrypted_password character varying DEFAULT ''::character varying NOT NULL,
    reset_password_token character varying,
    reset_password_sent_at timestamp(6) without time zone,
    remember_created_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    confirmation_token character varying,
    confirmed_at timestamp(6) without time zone,
    confirmation_sent_at timestamp(6) without time zone,
    unconfirmed_email character varying,
    role character varying DEFAULT 'user'::character varying NOT NULL,
    plan character varying DEFAULT 'free'::character varying NOT NULL,
    stripe_customer_id character varying,
    stripe_subscription_id character varying,
    subscription_status character varying,
    failed_attempts integer DEFAULT 0 NOT NULL,
    unlock_token character varying,
    locked_at timestamp(6) without time zone,
    stripe_event_at timestamp(6) without time zone,
    subscription_cancel_at timestamp(6) without time zone,
    analytics_consented_at timestamp(6) without time zone,
    activated_at timestamp(6) without time zone,
    google_uid character varying,
    signup_source character varying,
    signup_medium character varying,
    signup_campaign character varying,
    signup_landing_path character varying,
    locale character varying,
    claude_emails_through date,
    watchlist_move_percent integer,
    internal boolean DEFAULT false NOT NULL,
    pro_trial_ends_at timestamp(6) without time zone,
    welcome_emails_from date,
    welcome_emails_step integer DEFAULT 0 NOT NULL,
    pro_trial_wanted boolean DEFAULT false NOT NULL,
    session_token character varying,
    renewal_notice_sent_at timestamp(6) without time zone,
    last_visited_on date
);


--
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.users_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.users_id_seq OWNED BY public.users.id;


--
-- Name: watchlist_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.watchlist_items (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    asset_id bigint NOT NULL,
    moved_on date
);


--
-- Name: watchlist_items_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.watchlist_items_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: watchlist_items_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.watchlist_items_id_seq OWNED BY public.watchlist_items.id;


--
-- Name: access_tokens id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.access_tokens ALTER COLUMN id SET DEFAULT nextval('public.access_tokens_id_seq'::regclass);


--
-- Name: announced_pages id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.announced_pages ALTER COLUMN id SET DEFAULT nextval('public.announced_pages_id_seq'::regclass);


--
-- Name: arena_agents id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_agents ALTER COLUMN id SET DEFAULT nextval('public.arena_agents_id_seq'::regclass);


--
-- Name: arena_backtest_rounds id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_backtest_rounds ALTER COLUMN id SET DEFAULT nextval('public.arena_backtest_rounds_id_seq'::regclass);


--
-- Name: arena_backtests id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_backtests ALTER COLUMN id SET DEFAULT nextval('public.arena_backtests_id_seq'::regclass);


--
-- Name: arena_decisions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_decisions ALTER COLUMN id SET DEFAULT nextval('public.arena_decisions_id_seq'::regclass);


--
-- Name: arena_exit_limit_results id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_exit_limit_results ALTER COLUMN id SET DEFAULT nextval('public.arena_exit_limit_results_id_seq'::regclass);


--
-- Name: arena_follows id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_follows ALTER COLUMN id SET DEFAULT nextval('public.arena_follows_id_seq'::regclass);


--
-- Name: arena_letters id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_letters ALTER COLUMN id SET DEFAULT nextval('public.arena_letters_id_seq'::regclass);


--
-- Name: arena_monkey_bands id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_monkey_bands ALTER COLUMN id SET DEFAULT nextval('public.arena_monkey_bands_id_seq'::regclass);


--
-- Name: arena_offers id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_offers ALTER COLUMN id SET DEFAULT nextval('public.arena_offers_id_seq'::regclass);


--
-- Name: arena_positions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_positions ALTER COLUMN id SET DEFAULT nextval('public.arena_positions_id_seq'::regclass);


--
-- Name: arena_rounds id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_rounds ALTER COLUMN id SET DEFAULT nextval('public.arena_rounds_id_seq'::regclass);


--
-- Name: arena_setting_results id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_setting_results ALTER COLUMN id SET DEFAULT nextval('public.arena_setting_results_id_seq'::regclass);


--
-- Name: arena_settings_checks id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_settings_checks ALTER COLUMN id SET DEFAULT nextval('public.arena_settings_checks_id_seq'::regclass);


--
-- Name: arena_snapshots id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_snapshots ALTER COLUMN id SET DEFAULT nextval('public.arena_snapshots_id_seq'::regclass);


--
-- Name: arena_stock_results id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_stock_results ALTER COLUMN id SET DEFAULT nextval('public.arena_stock_results_id_seq'::regclass);


--
-- Name: arena_trades id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_trades ALTER COLUMN id SET DEFAULT nextval('public.arena_trades_id_seq'::regclass);


--
-- Name: asset_description_batches id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_description_batches ALTER COLUMN id SET DEFAULT nextval('public.asset_description_batches_id_seq'::regclass);


--
-- Name: asset_descriptions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_descriptions ALTER COLUMN id SET DEFAULT nextval('public.asset_descriptions_id_seq'::regclass);


--
-- Name: asset_peers id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_peers ALTER COLUMN id SET DEFAULT nextval('public.asset_peers_id_seq'::regclass);


--
-- Name: asset_sync_attempts id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_sync_attempts ALTER COLUMN id SET DEFAULT nextval('public.asset_sync_attempts_id_seq'::regclass);


--
-- Name: asset_sync_runs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_sync_runs ALTER COLUMN id SET DEFAULT nextval('public.asset_sync_runs_id_seq'::regclass);


--
-- Name: asset_values id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_values ALTER COLUMN id SET DEFAULT nextval('public.asset_values_id_seq'::regclass);


--
-- Name: assets id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.assets ALTER COLUMN id SET DEFAULT nextval('public.assets_id_seq'::regclass);


--
-- Name: assistant_usages id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.assistant_usages ALTER COLUMN id SET DEFAULT nextval('public.assistant_usages_id_seq'::regclass);


--
-- Name: commodities id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.commodities ALTER COLUMN id SET DEFAULT nextval('public.commodities_id_seq'::regclass);


--
-- Name: consent_tallies id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consent_tallies ALTER COLUMN id SET DEFAULT nextval('public.consent_tallies_id_seq'::regclass);


--
-- Name: consumer_prices id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consumer_prices ALTER COLUMN id SET DEFAULT nextval('public.consumer_prices_id_seq'::regclass);


--
-- Name: contest_players id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contest_players ALTER COLUMN id SET DEFAULT nextval('public.contest_players_id_seq'::regclass);


--
-- Name: contests id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contests ALTER COLUMN id SET DEFAULT nextval('public.contests_id_seq'::regclass);


--
-- Name: cross_email_mailboxes id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cross_email_mailboxes ALTER COLUMN id SET DEFAULT nextval('public.cross_email_mailboxes_id_seq'::regclass);


--
-- Name: cross_email_tallies id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cross_email_tallies ALTER COLUMN id SET DEFAULT nextval('public.cross_email_tallies_id_seq'::regclass);


--
-- Name: cross_emails id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cross_emails ALTER COLUMN id SET DEFAULT nextval('public.cross_emails_id_seq'::regclass);


--
-- Name: cryptos id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cryptos ALTER COLUMN id SET DEFAULT nextval('public.cryptos_id_seq'::regclass);


--
-- Name: database_backups id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.database_backups ALTER COLUMN id SET DEFAULT nextval('public.database_backups_id_seq'::regclass);


--
-- Name: etfs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etfs ALTER COLUMN id SET DEFAULT nextval('public.etfs_id_seq'::regclass);


--
-- Name: flipper_features id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flipper_features ALTER COLUMN id SET DEFAULT nextval('public.flipper_features_id_seq'::regclass);


--
-- Name: flipper_gates id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flipper_gates ALTER COLUMN id SET DEFAULT nextval('public.flipper_gates_id_seq'::regclass);


--
-- Name: foreign_exchanges id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.foreign_exchanges ALTER COLUMN id SET DEFAULT nextval('public.foreign_exchanges_id_seq'::regclass);


--
-- Name: indexes id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.indexes ALTER COLUMN id SET DEFAULT nextval('public.indexes_id_seq'::regclass);


--
-- Name: indicator_alerts id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.indicator_alerts ALTER COLUMN id SET DEFAULT nextval('public.indicator_alerts_id_seq'::regclass);


--
-- Name: indicator_snapshots id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.indicator_snapshots ALTER COLUMN id SET DEFAULT nextval('public.indicator_snapshots_id_seq'::regclass);


--
-- Name: interest_rates id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.interest_rates ALTER COLUMN id SET DEFAULT nextval('public.interest_rates_id_seq'::regclass);


--
-- Name: letter_mailboxes id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.letter_mailboxes ALTER COLUMN id SET DEFAULT nextval('public.letter_mailboxes_id_seq'::regclass);


--
-- Name: letter_tallies id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.letter_tallies ALTER COLUMN id SET DEFAULT nextval('public.letter_tallies_id_seq'::regclass);


--
-- Name: letters id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.letters ALTER COLUMN id SET DEFAULT nextval('public.letters_id_seq'::regclass);


--
-- Name: notable_events id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notable_events ALTER COLUMN id SET DEFAULT nextval('public.notable_events_id_seq'::regclass);


--
-- Name: oauth_access_grants id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_access_grants ALTER COLUMN id SET DEFAULT nextval('public.oauth_access_grants_id_seq'::regclass);


--
-- Name: oauth_access_tokens id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_access_tokens ALTER COLUMN id SET DEFAULT nextval('public.oauth_access_tokens_id_seq'::regclass);


--
-- Name: oauth_applications id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_applications ALTER COLUMN id SET DEFAULT nextval('public.oauth_applications_id_seq'::regclass);


--
-- Name: outbox_events id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.outbox_events ALTER COLUMN id SET DEFAULT nextval('public.outbox_events_id_seq'::regclass);


--
-- Name: price_alerts id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.price_alerts ALTER COLUMN id SET DEFAULT nextval('public.price_alerts_id_seq'::regclass);


--
-- Name: push_subscriptions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.push_subscriptions ALTER COLUMN id SET DEFAULT nextval('public.push_subscriptions_id_seq'::regclass);


--
-- Name: saved_screener_matches id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_screener_matches ALTER COLUMN id SET DEFAULT nextval('public.saved_screener_matches_id_seq'::regclass);


--
-- Name: saved_screeners id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_screeners ALTER COLUMN id SET DEFAULT nextval('public.saved_screeners_id_seq'::regclass);


--
-- Name: screener_usages id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.screener_usages ALTER COLUMN id SET DEFAULT nextval('public.screener_usages_id_seq'::regclass);


--
-- Name: share_pictures id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.share_pictures ALTER COLUMN id SET DEFAULT nextval('public.share_pictures_id_seq'::regclass);


--
-- Name: stocks id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stocks ALTER COLUMN id SET DEFAULT nextval('public.stocks_id_seq'::regclass);


--
-- Name: stripe_events id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stripe_events ALTER COLUMN id SET DEFAULT nextval('public.stripe_events_id_seq'::regclass);


--
-- Name: user_chart_preferences id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_chart_preferences ALTER COLUMN id SET DEFAULT nextval('public.user_chart_preferences_id_seq'::regclass);


--
-- Name: user_layout_preferences id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_layout_preferences ALTER COLUMN id SET DEFAULT nextval('public.user_layout_preferences_id_seq'::regclass);


--
-- Name: users id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- Name: watchlist_items id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.watchlist_items ALTER COLUMN id SET DEFAULT nextval('public.watchlist_items_id_seq'::regclass);


--
-- Name: access_tokens access_tokens_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.access_tokens
    ADD CONSTRAINT access_tokens_pkey PRIMARY KEY (id);


--
-- Name: announced_pages announced_pages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.announced_pages
    ADD CONSTRAINT announced_pages_pkey PRIMARY KEY (id);


--
-- Name: ar_internal_metadata ar_internal_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ar_internal_metadata
    ADD CONSTRAINT ar_internal_metadata_pkey PRIMARY KEY (key);


--
-- Name: arena_agents arena_agents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_agents
    ADD CONSTRAINT arena_agents_pkey PRIMARY KEY (id);


--
-- Name: arena_backtest_rounds arena_backtest_rounds_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_backtest_rounds
    ADD CONSTRAINT arena_backtest_rounds_pkey PRIMARY KEY (id);


--
-- Name: arena_backtests arena_backtests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_backtests
    ADD CONSTRAINT arena_backtests_pkey PRIMARY KEY (id);


--
-- Name: arena_decisions arena_decisions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_decisions
    ADD CONSTRAINT arena_decisions_pkey PRIMARY KEY (id);


--
-- Name: arena_exit_limit_results arena_exit_limit_results_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_exit_limit_results
    ADD CONSTRAINT arena_exit_limit_results_pkey PRIMARY KEY (id);


--
-- Name: arena_follows arena_follows_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_follows
    ADD CONSTRAINT arena_follows_pkey PRIMARY KEY (id);


--
-- Name: arena_letters arena_letters_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_letters
    ADD CONSTRAINT arena_letters_pkey PRIMARY KEY (id);


--
-- Name: arena_monkey_bands arena_monkey_bands_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_monkey_bands
    ADD CONSTRAINT arena_monkey_bands_pkey PRIMARY KEY (id);


--
-- Name: arena_offers arena_offers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_offers
    ADD CONSTRAINT arena_offers_pkey PRIMARY KEY (id);


--
-- Name: arena_positions arena_positions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_positions
    ADD CONSTRAINT arena_positions_pkey PRIMARY KEY (id);


--
-- Name: arena_rounds arena_rounds_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_rounds
    ADD CONSTRAINT arena_rounds_pkey PRIMARY KEY (id);


--
-- Name: arena_setting_results arena_setting_results_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_setting_results
    ADD CONSTRAINT arena_setting_results_pkey PRIMARY KEY (id);


--
-- Name: arena_settings_checks arena_settings_checks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_settings_checks
    ADD CONSTRAINT arena_settings_checks_pkey PRIMARY KEY (id);


--
-- Name: arena_snapshots arena_snapshots_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_snapshots
    ADD CONSTRAINT arena_snapshots_pkey PRIMARY KEY (id);


--
-- Name: arena_stock_results arena_stock_results_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_stock_results
    ADD CONSTRAINT arena_stock_results_pkey PRIMARY KEY (id);


--
-- Name: arena_trades arena_trades_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_trades
    ADD CONSTRAINT arena_trades_pkey PRIMARY KEY (id);


--
-- Name: asset_description_batches asset_description_batches_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_description_batches
    ADD CONSTRAINT asset_description_batches_pkey PRIMARY KEY (id);


--
-- Name: asset_descriptions asset_descriptions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_descriptions
    ADD CONSTRAINT asset_descriptions_pkey PRIMARY KEY (id);


--
-- Name: asset_peers asset_peers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_peers
    ADD CONSTRAINT asset_peers_pkey PRIMARY KEY (id);


--
-- Name: asset_sync_attempts asset_sync_attempts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_sync_attempts
    ADD CONSTRAINT asset_sync_attempts_pkey PRIMARY KEY (id);


--
-- Name: asset_sync_runs asset_sync_runs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_sync_runs
    ADD CONSTRAINT asset_sync_runs_pkey PRIMARY KEY (id);


--
-- Name: asset_values asset_values_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_values
    ADD CONSTRAINT asset_values_pkey PRIMARY KEY (id);


--
-- Name: assets assets_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.assets
    ADD CONSTRAINT assets_pkey PRIMARY KEY (id);


--
-- Name: assistant_usages assistant_usages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.assistant_usages
    ADD CONSTRAINT assistant_usages_pkey PRIMARY KEY (id);


--
-- Name: commodities commodities_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.commodities
    ADD CONSTRAINT commodities_pkey PRIMARY KEY (id);


--
-- Name: consent_tallies consent_tallies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consent_tallies
    ADD CONSTRAINT consent_tallies_pkey PRIMARY KEY (id);


--
-- Name: consumer_prices consumer_prices_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consumer_prices
    ADD CONSTRAINT consumer_prices_pkey PRIMARY KEY (id);


--
-- Name: contest_players contest_players_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contest_players
    ADD CONSTRAINT contest_players_pkey PRIMARY KEY (id);


--
-- Name: contests contests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contests
    ADD CONSTRAINT contests_pkey PRIMARY KEY (id);


--
-- Name: cross_email_mailboxes cross_email_mailboxes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cross_email_mailboxes
    ADD CONSTRAINT cross_email_mailboxes_pkey PRIMARY KEY (id);


--
-- Name: cross_email_tallies cross_email_tallies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cross_email_tallies
    ADD CONSTRAINT cross_email_tallies_pkey PRIMARY KEY (id);


--
-- Name: cross_emails cross_emails_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cross_emails
    ADD CONSTRAINT cross_emails_pkey PRIMARY KEY (id);


--
-- Name: cryptos cryptos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cryptos
    ADD CONSTRAINT cryptos_pkey PRIMARY KEY (id);


--
-- Name: database_backups database_backups_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.database_backups
    ADD CONSTRAINT database_backups_pkey PRIMARY KEY (id);


--
-- Name: etfs etfs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etfs
    ADD CONSTRAINT etfs_pkey PRIMARY KEY (id);


--
-- Name: flipper_features flipper_features_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flipper_features
    ADD CONSTRAINT flipper_features_pkey PRIMARY KEY (id);


--
-- Name: flipper_gates flipper_gates_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flipper_gates
    ADD CONSTRAINT flipper_gates_pkey PRIMARY KEY (id);


--
-- Name: foreign_exchanges foreign_exchanges_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.foreign_exchanges
    ADD CONSTRAINT foreign_exchanges_pkey PRIMARY KEY (id);


--
-- Name: indexes indexes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.indexes
    ADD CONSTRAINT indexes_pkey PRIMARY KEY (id);


--
-- Name: indicator_alerts indicator_alerts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.indicator_alerts
    ADD CONSTRAINT indicator_alerts_pkey PRIMARY KEY (id);


--
-- Name: indicator_snapshots indicator_snapshots_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.indicator_snapshots
    ADD CONSTRAINT indicator_snapshots_pkey PRIMARY KEY (id);


--
-- Name: interest_rates interest_rates_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.interest_rates
    ADD CONSTRAINT interest_rates_pkey PRIMARY KEY (id);


--
-- Name: letter_mailboxes letter_mailboxes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.letter_mailboxes
    ADD CONSTRAINT letter_mailboxes_pkey PRIMARY KEY (id);


--
-- Name: letter_tallies letter_tallies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.letter_tallies
    ADD CONSTRAINT letter_tallies_pkey PRIMARY KEY (id);


--
-- Name: letters letters_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.letters
    ADD CONSTRAINT letters_pkey PRIMARY KEY (id);


--
-- Name: notable_events notable_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notable_events
    ADD CONSTRAINT notable_events_pkey PRIMARY KEY (id);


--
-- Name: oauth_access_grants oauth_access_grants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_access_grants
    ADD CONSTRAINT oauth_access_grants_pkey PRIMARY KEY (id);


--
-- Name: oauth_access_tokens oauth_access_tokens_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_access_tokens
    ADD CONSTRAINT oauth_access_tokens_pkey PRIMARY KEY (id);


--
-- Name: oauth_applications oauth_applications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_applications
    ADD CONSTRAINT oauth_applications_pkey PRIMARY KEY (id);


--
-- Name: outbox_events outbox_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.outbox_events
    ADD CONSTRAINT outbox_events_pkey PRIMARY KEY (id);


--
-- Name: price_alerts price_alerts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.price_alerts
    ADD CONSTRAINT price_alerts_pkey PRIMARY KEY (id);


--
-- Name: push_subscriptions push_subscriptions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.push_subscriptions
    ADD CONSTRAINT push_subscriptions_pkey PRIMARY KEY (id);


--
-- Name: saved_screener_matches saved_screener_matches_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_screener_matches
    ADD CONSTRAINT saved_screener_matches_pkey PRIMARY KEY (id);


--
-- Name: saved_screeners saved_screeners_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_screeners
    ADD CONSTRAINT saved_screeners_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: screener_usages screener_usages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.screener_usages
    ADD CONSTRAINT screener_usages_pkey PRIMARY KEY (id);


--
-- Name: share_pictures share_pictures_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.share_pictures
    ADD CONSTRAINT share_pictures_pkey PRIMARY KEY (id);


--
-- Name: stocks stocks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stocks
    ADD CONSTRAINT stocks_pkey PRIMARY KEY (id);


--
-- Name: stripe_events stripe_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stripe_events
    ADD CONSTRAINT stripe_events_pkey PRIMARY KEY (id);


--
-- Name: user_chart_preferences user_chart_preferences_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_chart_preferences
    ADD CONSTRAINT user_chart_preferences_pkey PRIMARY KEY (id);


--
-- Name: user_layout_preferences user_layout_preferences_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_layout_preferences
    ADD CONSTRAINT user_layout_preferences_pkey PRIMARY KEY (id);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: watchlist_items watchlist_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.watchlist_items
    ADD CONSTRAINT watchlist_items_pkey PRIMARY KEY (id);


--
-- Name: idx_on_kind_subject_variant_occurred_on_90001d2a45; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_on_kind_subject_variant_occurred_on_90001d2a45 ON public.notable_events USING btree (kind, subject, variant, occurred_on);


--
-- Name: idx_on_user_id_example_key_example_symbol_9aaf4d9bd6; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_on_user_id_example_key_example_symbol_9aaf4d9bd6 ON public.arena_follows USING btree (user_id, example_key, example_symbol);


--
-- Name: index_access_tokens_on_digest; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_access_tokens_on_digest ON public.access_tokens USING btree (digest);


--
-- Name: index_access_tokens_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_access_tokens_on_user_id ON public.access_tokens USING btree (user_id);


--
-- Name: index_announced_pages_on_url; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_announced_pages_on_url ON public.announced_pages USING btree (url);


--
-- Name: index_arena_agents_on_horizon_and_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_agents_on_horizon_and_active ON public.arena_agents USING btree (horizon, active);


--
-- Name: index_arena_agents_on_public_and_horizon; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_agents_on_public_and_horizon ON public.arena_agents USING btree (public, horizon);


--
-- Name: index_arena_agents_on_slug; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_agents_on_slug ON public.arena_agents USING btree (slug);


--
-- Name: index_arena_agents_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_agents_on_user_id ON public.arena_agents USING btree (user_id);


--
-- Name: index_arena_backtest_rounds_on_arena_backtest_id_and_position; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_backtest_rounds_on_arena_backtest_id_and_position ON public.arena_backtest_rounds USING btree (arena_backtest_id, "position");


--
-- Name: index_arena_backtests_on_example_key_and_example_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_backtests_on_example_key_and_example_symbol ON public.arena_backtests USING btree (example_key, example_symbol) NULLS NOT DISTINCT WHERE (example_key IS NOT NULL);


--
-- Name: index_arena_backtests_on_kept_for_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_backtests_on_kept_for_id ON public.arena_backtests USING btree (kept_for_id);


--
-- Name: index_arena_backtests_on_origin_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_backtests_on_origin_id ON public.arena_backtests USING btree (origin_id);


--
-- Name: index_arena_backtests_on_token; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_backtests_on_token ON public.arena_backtests USING btree (token);


--
-- Name: index_arena_backtests_on_user_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_backtests_on_user_id_and_created_at ON public.arena_backtests USING btree (user_id, created_at);


--
-- Name: index_arena_backtests_on_user_id_and_fingerprint; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_backtests_on_user_id_and_fingerprint ON public.arena_backtests USING btree (user_id, fingerprint);


--
-- Name: index_arena_backtests_on_user_id_and_traded_symbols; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_backtests_on_user_id_and_traded_symbols ON public.arena_backtests USING btree (user_id, traded_symbols);


--
-- Name: index_arena_decisions_on_arena_agent_id_and_as_of; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_decisions_on_arena_agent_id_and_as_of ON public.arena_decisions USING btree (arena_agent_id, as_of);


--
-- Name: index_arena_exit_limit_results_on_test; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_exit_limit_results_on_test ON public.arena_exit_limit_results USING btree (example_key, example_symbol, stop_loss, trailing_stop, take_profit) NULLS NOT DISTINCT;


--
-- Name: index_arena_letters_on_arena_round_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_letters_on_arena_round_id ON public.arena_letters USING btree (arena_round_id);


--
-- Name: index_arena_monkey_bands_on_horizon_and_started_on_and_ends_on; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_monkey_bands_on_horizon_and_started_on_and_ends_on ON public.arena_monkey_bands USING btree (horizon, started_on, ends_on);


--
-- Name: index_arena_offers_on_arena_decision_id_and_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_offers_on_arena_decision_id_and_asset_id ON public.arena_offers USING btree (arena_decision_id, asset_id);


--
-- Name: index_arena_offers_on_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_offers_on_asset_id ON public.arena_offers USING btree (asset_id);


--
-- Name: index_arena_positions_on_arena_round_id_and_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_positions_on_arena_round_id_and_status ON public.arena_positions USING btree (arena_round_id, status);


--
-- Name: index_arena_positions_on_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_positions_on_asset_id ON public.arena_positions USING btree (asset_id);


--
-- Name: index_arena_rounds_on_arena_agent_id_and_started_on; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_rounds_on_arena_agent_id_and_started_on ON public.arena_rounds USING btree (arena_agent_id, started_on);


--
-- Name: index_arena_rounds_on_horizon_and_status_and_ends_on; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_rounds_on_horizon_and_status_and_ends_on ON public.arena_rounds USING btree (horizon, status, ends_on);


--
-- Name: index_arena_rounds_one_open_per_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_rounds_one_open_per_agent ON public.arena_rounds USING btree (arena_agent_id) WHERE ((status)::text = 'open'::text);


--
-- Name: index_arena_setting_results_on_test; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_setting_results_on_test ON public.arena_setting_results USING btree (example_key, example_symbol, indicator, field, value, step) NULLS NOT DISTINCT;


--
-- Name: index_arena_settings_checks_on_arena_backtest_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_settings_checks_on_arena_backtest_id ON public.arena_settings_checks USING btree (arena_backtest_id);


--
-- Name: index_arena_snapshots_on_arena_round_id_and_date; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_snapshots_on_arena_round_id_and_date ON public.arena_snapshots USING btree (arena_round_id, date);


--
-- Name: index_arena_stock_results_on_data_through; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_stock_results_on_data_through ON public.arena_stock_results USING btree (data_through);


--
-- Name: index_arena_stock_results_on_example_symbol_and_example_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_stock_results_on_example_symbol_and_example_key ON public.arena_stock_results USING btree (example_symbol, example_key);


--
-- Name: index_arena_trades_idempotency; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_arena_trades_idempotency ON public.arena_trades USING btree (arena_round_id, asset_id, side, executed_on);


--
-- Name: index_arena_trades_on_arena_round_id_and_executed_on; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_trades_on_arena_round_id_and_executed_on ON public.arena_trades USING btree (arena_round_id, executed_on);


--
-- Name: index_arena_trades_on_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_arena_trades_on_asset_id ON public.arena_trades USING btree (asset_id);


--
-- Name: index_asset_description_batches_on_anthropic_batch_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_asset_description_batches_on_anthropic_batch_id ON public.asset_description_batches USING btree (anthropic_batch_id);


--
-- Name: index_asset_descriptions_on_asset_id_and_locale; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_asset_descriptions_on_asset_id_and_locale ON public.asset_descriptions USING btree (asset_id, locale);


--
-- Name: index_asset_peers_on_asset_id_and_peer_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_asset_peers_on_asset_id_and_peer_id ON public.asset_peers USING btree (asset_id, peer_id);


--
-- Name: index_asset_peers_on_peer_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_asset_peers_on_peer_id ON public.asset_peers USING btree (peer_id);


--
-- Name: index_asset_sync_attempts_on_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_asset_sync_attempts_on_asset_id ON public.asset_sync_attempts USING btree (asset_id);


--
-- Name: index_asset_sync_attempts_on_asset_sync_run_id_and_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_asset_sync_attempts_on_asset_sync_run_id_and_status ON public.asset_sync_attempts USING btree (asset_sync_run_id, status);


--
-- Name: index_asset_sync_attempts_on_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_asset_sync_attempts_on_created_at ON public.asset_sync_attempts USING btree (created_at);


--
-- Name: index_asset_sync_attempts_on_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_asset_sync_attempts_on_symbol ON public.asset_sync_attempts USING btree (symbol);


--
-- Name: index_asset_sync_runs_on_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_asset_sync_runs_on_created_at ON public.asset_sync_runs USING btree (created_at);


--
-- Name: index_asset_values_on_asset_id_and_date; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_asset_values_on_asset_id_and_date ON public.asset_values USING btree (asset_id, date);


--
-- Name: index_assets_on_assetable; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_assets_on_assetable ON public.assets USING btree (assetable_type, assetable_id);


--
-- Name: index_assets_on_current_price_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_assets_on_current_price_date ON public.assets USING btree (current_price_date);


--
-- Name: index_assets_on_last_synced_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_assets_on_last_synced_at ON public.assets USING btree (last_synced_at);


--
-- Name: index_assets_on_lower_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_assets_on_lower_name ON public.assets USING btree (lower((name)::text));


--
-- Name: index_assets_on_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_assets_on_symbol ON public.assets USING btree (symbol);


--
-- Name: index_assistant_usages_on_used_on; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_assistant_usages_on_used_on ON public.assistant_usages USING btree (used_on);


--
-- Name: index_assistant_usages_on_user_id_and_used_on; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_assistant_usages_on_user_id_and_used_on ON public.assistant_usages USING btree (user_id, used_on);


--
-- Name: index_consent_tallies_on_day_and_choice; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_consent_tallies_on_day_and_choice ON public.consent_tallies USING btree (day, choice);


--
-- Name: index_consumer_prices_on_series_id_and_month; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_consumer_prices_on_series_id_and_month ON public.consumer_prices USING btree (series_id, month);


--
-- Name: index_contest_players_on_link_secret; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_contest_players_on_link_secret ON public.contest_players USING btree (link_secret);


--
-- Name: index_contest_players_on_nickname; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_contest_players_on_nickname ON public.contest_players USING btree (contest_id, lower((nickname)::text));


--
-- Name: index_contests_on_ends_on; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_contests_on_ends_on ON public.contests USING btree (ends_on);


--
-- Name: index_contests_on_join_secret; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_contests_on_join_secret ON public.contests USING btree (join_secret);


--
-- Name: index_contests_on_next_contest_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_contests_on_next_contest_id ON public.contests USING btree (next_contest_id);


--
-- Name: index_contests_on_organiser_secret; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_contests_on_organiser_secret ON public.contests USING btree (organiser_secret);


--
-- Name: index_cross_email_mailboxes_on_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_cross_email_mailboxes_on_created_at ON public.cross_email_mailboxes USING btree (created_at);


--
-- Name: index_cross_email_mailboxes_on_digest_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_cross_email_mailboxes_on_digest_and_created_at ON public.cross_email_mailboxes USING btree (digest, created_at);


--
-- Name: index_cross_email_tallies_on_day_and_event; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_cross_email_tallies_on_day_and_event ON public.cross_email_tallies USING btree (day, event);


--
-- Name: index_cross_emails_on_asset_id_and_confirmed_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_cross_emails_on_asset_id_and_confirmed_at ON public.cross_emails USING btree (asset_id, confirmed_at);


--
-- Name: index_cross_emails_on_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_cross_emails_on_created_at ON public.cross_emails USING btree (created_at);


--
-- Name: index_cross_emails_on_email_and_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_cross_emails_on_email_and_asset_id ON public.cross_emails USING btree (email, asset_id);


--
-- Name: index_flipper_features_on_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_flipper_features_on_key ON public.flipper_features USING btree (key);


--
-- Name: index_flipper_gates_on_feature_key_and_key_and_value; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_flipper_gates_on_feature_key_and_key_and_value ON public.flipper_gates USING btree (feature_key, key, value);


--
-- Name: index_foreign_exchanges_on_base_currency; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_foreign_exchanges_on_base_currency ON public.foreign_exchanges USING btree (base_currency);


--
-- Name: index_foreign_exchanges_on_quote_currency; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_foreign_exchanges_on_quote_currency ON public.foreign_exchanges USING btree (quote_currency);


--
-- Name: index_indicator_alerts_on_asset_id_and_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_indicator_alerts_on_asset_id_and_active ON public.indicator_alerts USING btree (asset_id, active);


--
-- Name: index_indicator_alerts_on_user_id_and_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_indicator_alerts_on_user_id_and_active ON public.indicator_alerts USING btree (user_id, active);


--
-- Name: index_indicator_snapshots_on_asset_id_and_spec_key_and_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_indicator_snapshots_on_asset_id_and_spec_key_and_date ON public.indicator_snapshots USING btree (asset_id, spec_key, date);


--
-- Name: index_indicator_snapshots_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_indicator_snapshots_uniqueness ON public.indicator_snapshots USING btree (asset_id, date, spec_key);


--
-- Name: index_letter_mailboxes_on_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_letter_mailboxes_on_created_at ON public.letter_mailboxes USING btree (created_at);


--
-- Name: index_letter_mailboxes_on_digest_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_letter_mailboxes_on_digest_and_created_at ON public.letter_mailboxes USING btree (digest, created_at);


--
-- Name: index_letter_tallies_on_day_and_event; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_letter_tallies_on_day_and_event ON public.letter_tallies USING btree (day, event);


--
-- Name: index_letters_on_confirmed_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_letters_on_confirmed_at ON public.letters USING btree (confirmed_at);


--
-- Name: index_letters_on_email; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_letters_on_email ON public.letters USING btree (email);


--
-- Name: index_letters_on_link_secret; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_letters_on_link_secret ON public.letters USING btree (link_secret);


--
-- Name: index_notable_events_on_emailed_on; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_notable_events_on_emailed_on ON public.notable_events USING btree (emailed_on);


--
-- Name: index_oauth_access_grants_on_access_token_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_oauth_access_grants_on_access_token_id ON public.oauth_access_grants USING btree (access_token_id);


--
-- Name: index_oauth_access_grants_on_application_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_oauth_access_grants_on_application_id ON public.oauth_access_grants USING btree (application_id);


--
-- Name: index_oauth_access_grants_on_resource_owner_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_oauth_access_grants_on_resource_owner_id ON public.oauth_access_grants USING btree (resource_owner_id);


--
-- Name: index_oauth_access_grants_on_token; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_oauth_access_grants_on_token ON public.oauth_access_grants USING btree (token);


--
-- Name: index_oauth_access_tokens_on_application_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_oauth_access_tokens_on_application_id ON public.oauth_access_tokens USING btree (application_id);


--
-- Name: index_oauth_access_tokens_on_previous_refresh_token; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_oauth_access_tokens_on_previous_refresh_token ON public.oauth_access_tokens USING btree (previous_refresh_token, created_at);


--
-- Name: index_oauth_access_tokens_on_refresh_token; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_oauth_access_tokens_on_refresh_token ON public.oauth_access_tokens USING btree (refresh_token);


--
-- Name: index_oauth_access_tokens_on_resource_owner_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_oauth_access_tokens_on_resource_owner_id ON public.oauth_access_tokens USING btree (resource_owner_id);


--
-- Name: index_oauth_access_tokens_on_token; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_oauth_access_tokens_on_token ON public.oauth_access_tokens USING btree (token);


--
-- Name: index_oauth_applications_on_uid; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_oauth_applications_on_uid ON public.oauth_applications USING btree (uid);


--
-- Name: index_outbox_events_on_aggregate_type_and_aggregate_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_outbox_events_on_aggregate_type_and_aggregate_id ON public.outbox_events USING btree (aggregate_type, aggregate_id);


--
-- Name: index_outbox_events_unprocessed; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_outbox_events_unprocessed ON public.outbox_events USING btree (created_at) WHERE (processed_at IS NULL);


--
-- Name: index_price_alerts_on_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_price_alerts_on_asset_id ON public.price_alerts USING btree (asset_id);


--
-- Name: index_price_alerts_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_price_alerts_on_user_id ON public.price_alerts USING btree (user_id);


--
-- Name: index_push_subscriptions_on_endpoint; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_push_subscriptions_on_endpoint ON public.push_subscriptions USING btree (endpoint);


--
-- Name: index_push_subscriptions_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_push_subscriptions_on_user_id ON public.push_subscriptions USING btree (user_id);


--
-- Name: index_saved_screener_matches_on_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_saved_screener_matches_on_asset_id ON public.saved_screener_matches USING btree (asset_id);


--
-- Name: index_saved_screener_matches_on_saved_screener_id_and_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_saved_screener_matches_on_saved_screener_id_and_asset_id ON public.saved_screener_matches USING btree (saved_screener_id, asset_id);


--
-- Name: index_saved_screeners_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_saved_screeners_on_user_id ON public.saved_screeners USING btree (user_id);


--
-- Name: index_screener_usages_on_user_id_and_scan_date_and_fingerprint; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_screener_usages_on_user_id_and_scan_date_and_fingerprint ON public.screener_usages USING btree (user_id, scan_date, fingerprint);


--
-- Name: index_share_pictures_on_kind_and_subject_and_locale; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_share_pictures_on_kind_and_subject_and_locale ON public.share_pictures USING btree (kind, subject, locale);


--
-- Name: index_share_pictures_on_kind_and_updated_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_share_pictures_on_kind_and_updated_at ON public.share_pictures USING btree (kind, updated_at);


--
-- Name: index_share_pictures_on_updated_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_share_pictures_on_updated_at ON public.share_pictures USING btree (updated_at);


--
-- Name: index_stripe_events_on_stripe_event_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_stripe_events_on_stripe_event_id ON public.stripe_events USING btree (stripe_event_id);


--
-- Name: index_user_chart_preferences_on_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_user_chart_preferences_on_asset_id ON public.user_chart_preferences USING btree (asset_id);


--
-- Name: index_user_chart_preferences_on_user_id_and_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_user_chart_preferences_on_user_id_and_asset_id ON public.user_chart_preferences USING btree (user_id, asset_id);


--
-- Name: index_user_layout_preferences_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_user_layout_preferences_on_user_id ON public.user_layout_preferences USING btree (user_id);


--
-- Name: index_users_on_email; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_email ON public.users USING btree (email);


--
-- Name: index_users_on_google_uid; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_google_uid ON public.users USING btree (google_uid);


--
-- Name: index_users_on_reset_password_token; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_reset_password_token ON public.users USING btree (reset_password_token);


--
-- Name: index_users_on_role; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_users_on_role ON public.users USING btree (role);


--
-- Name: index_users_on_stripe_customer_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_stripe_customer_id ON public.users USING btree (stripe_customer_id);


--
-- Name: index_users_on_stripe_subscription_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_stripe_subscription_id ON public.users USING btree (stripe_subscription_id);


--
-- Name: index_users_on_unlock_token; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_unlock_token ON public.users USING btree (unlock_token);


--
-- Name: index_watchlist_items_on_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_watchlist_items_on_asset_id ON public.watchlist_items USING btree (asset_id);


--
-- Name: index_watchlist_items_on_user_id_and_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_watchlist_items_on_user_id_and_asset_id ON public.watchlist_items USING btree (user_id, asset_id);


--
-- Name: asset_peers fk_rails_05cb6ce696; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_peers
    ADD CONSTRAINT fk_rails_05cb6ce696 FOREIGN KEY (asset_id) REFERENCES public.assets(id) ON DELETE CASCADE;


--
-- Name: watchlist_items fk_rails_077cf8f283; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.watchlist_items
    ADD CONSTRAINT fk_rails_077cf8f283 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: arena_agents fk_rails_0fccb092b4; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_agents
    ADD CONSTRAINT fk_rails_0fccb092b4 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: asset_sync_attempts fk_rails_1b02ad65f2; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_sync_attempts
    ADD CONSTRAINT fk_rails_1b02ad65f2 FOREIGN KEY (asset_id) REFERENCES public.assets(id);


--
-- Name: asset_descriptions fk_rails_20100a1dca; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_descriptions
    ADD CONSTRAINT fk_rails_20100a1dca FOREIGN KEY (asset_id) REFERENCES public.assets(id);


--
-- Name: indicator_snapshots fk_rails_2f4aa3dcac; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.indicator_snapshots
    ADD CONSTRAINT fk_rails_2f4aa3dcac FOREIGN KEY (asset_id) REFERENCES public.assets(id);


--
-- Name: asset_values fk_rails_3046c0b554; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_values
    ADD CONSTRAINT fk_rails_3046c0b554 FOREIGN KEY (asset_id) REFERENCES public.assets(id);


--
-- Name: oauth_access_grants fk_rails_330c32d8d9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_access_grants
    ADD CONSTRAINT fk_rails_330c32d8d9 FOREIGN KEY (resource_owner_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: arena_backtest_rounds fk_rails_331a38765f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_backtest_rounds
    ADD CONSTRAINT fk_rails_331a38765f FOREIGN KEY (arena_backtest_id) REFERENCES public.arena_backtests(id) ON DELETE CASCADE;


--
-- Name: push_subscriptions fk_rails_43d43720fc; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.push_subscriptions
    ADD CONSTRAINT fk_rails_43d43720fc FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: screener_usages fk_rails_48fdb09c11; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.screener_usages
    ADD CONSTRAINT fk_rails_48fdb09c11 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: price_alerts fk_rails_49aac91261; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.price_alerts
    ADD CONSTRAINT fk_rails_49aac91261 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: watchlist_items fk_rails_4ca66e42c4; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.watchlist_items
    ADD CONSTRAINT fk_rails_4ca66e42c4 FOREIGN KEY (asset_id) REFERENCES public.assets(id);


--
-- Name: arena_rounds fk_rails_4d10d7688b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_rounds
    ADD CONSTRAINT fk_rails_4d10d7688b FOREIGN KEY (arena_agent_id) REFERENCES public.arena_agents(id);


--
-- Name: cross_emails fk_rails_4f7ed1bea8; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cross_emails
    ADD CONSTRAINT fk_rails_4f7ed1bea8 FOREIGN KEY (asset_id) REFERENCES public.assets(id) ON DELETE CASCADE;


--
-- Name: asset_sync_attempts fk_rails_51327c7b91; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_sync_attempts
    ADD CONSTRAINT fk_rails_51327c7b91 FOREIGN KEY (asset_sync_run_id) REFERENCES public.asset_sync_runs(id);


--
-- Name: arena_positions fk_rails_5a984efe78; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_positions
    ADD CONSTRAINT fk_rails_5a984efe78 FOREIGN KEY (asset_id) REFERENCES public.assets(id);


--
-- Name: asset_peers fk_rails_5e03c867fb; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_peers
    ADD CONSTRAINT fk_rails_5e03c867fb FOREIGN KEY (peer_id) REFERENCES public.assets(id) ON DELETE CASCADE;


--
-- Name: user_chart_preferences fk_rails_5ebe82fd50; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_chart_preferences
    ADD CONSTRAINT fk_rails_5ebe82fd50 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: arena_decisions fk_rails_633d75a4ae; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_decisions
    ADD CONSTRAINT fk_rails_633d75a4ae FOREIGN KEY (arena_agent_id) REFERENCES public.arena_agents(id);


--
-- Name: arena_snapshots fk_rails_64ac153d44; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_snapshots
    ADD CONSTRAINT fk_rails_64ac153d44 FOREIGN KEY (arena_round_id) REFERENCES public.arena_rounds(id);


--
-- Name: oauth_access_tokens fk_rails_732cb83ab7; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_access_tokens
    ADD CONSTRAINT fk_rails_732cb83ab7 FOREIGN KEY (application_id) REFERENCES public.oauth_applications(id);


--
-- Name: arena_trades fk_rails_7372339ec7; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_trades
    ADD CONSTRAINT fk_rails_7372339ec7 FOREIGN KEY (arena_round_id) REFERENCES public.arena_rounds(id);


--
-- Name: assistant_usages fk_rails_74e2dae05d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.assistant_usages
    ADD CONSTRAINT fk_rails_74e2dae05d FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: arena_offers fk_rails_760b179ec9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_offers
    ADD CONSTRAINT fk_rails_760b179ec9 FOREIGN KEY (arena_decision_id) REFERENCES public.arena_decisions(id) ON DELETE CASCADE;


--
-- Name: arena_positions fk_rails_76100eedb9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_positions
    ADD CONSTRAINT fk_rails_76100eedb9 FOREIGN KEY (arena_round_id) REFERENCES public.arena_rounds(id);


--
-- Name: saved_screener_matches fk_rails_7ae8cfdd87; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_screener_matches
    ADD CONSTRAINT fk_rails_7ae8cfdd87 FOREIGN KEY (asset_id) REFERENCES public.assets(id);


--
-- Name: contests fk_rails_7c7f717682; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contests
    ADD CONSTRAINT fk_rails_7c7f717682 FOREIGN KEY (next_contest_id) REFERENCES public.contests(id) ON DELETE SET NULL;


--
-- Name: indicator_alerts fk_rails_7c9ea5b3f1; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.indicator_alerts
    ADD CONSTRAINT fk_rails_7c9ea5b3f1 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: user_layout_preferences fk_rails_924bf8bca6; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_layout_preferences
    ADD CONSTRAINT fk_rails_924bf8bca6 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: arena_backtests fk_rails_9490017147; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_backtests
    ADD CONSTRAINT fk_rails_9490017147 FOREIGN KEY (kept_for_id) REFERENCES public.arena_backtests(id) ON DELETE SET NULL;


--
-- Name: access_tokens fk_rails_96fc070778; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.access_tokens
    ADD CONSTRAINT fk_rails_96fc070778 FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: arena_backtests fk_rails_a357b8c4cd; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_backtests
    ADD CONSTRAINT fk_rails_a357b8c4cd FOREIGN KEY (origin_id) REFERENCES public.arena_backtests(id) ON DELETE SET NULL;


--
-- Name: contest_players fk_rails_a73346120a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contest_players
    ADD CONSTRAINT fk_rails_a73346120a FOREIGN KEY (contest_id) REFERENCES public.contests(id) ON DELETE CASCADE;


--
-- Name: oauth_access_grants fk_rails_b4b53e07b8; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_access_grants
    ADD CONSTRAINT fk_rails_b4b53e07b8 FOREIGN KEY (application_id) REFERENCES public.oauth_applications(id);


--
-- Name: saved_screeners fk_rails_c34d4f809a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_screeners
    ADD CONSTRAINT fk_rails_c34d4f809a FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: arena_backtests fk_rails_c81649cff9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_backtests
    ADD CONSTRAINT fk_rails_c81649cff9 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: arena_offers fk_rails_c910e619df; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_offers
    ADD CONSTRAINT fk_rails_c910e619df FOREIGN KEY (asset_id) REFERENCES public.assets(id) ON DELETE CASCADE;


--
-- Name: indicator_alerts fk_rails_cbfc4c057b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.indicator_alerts
    ADD CONSTRAINT fk_rails_cbfc4c057b FOREIGN KEY (asset_id) REFERENCES public.assets(id);


--
-- Name: price_alerts fk_rails_d4fe0edd99; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.price_alerts
    ADD CONSTRAINT fk_rails_d4fe0edd99 FOREIGN KEY (asset_id) REFERENCES public.assets(id);


--
-- Name: saved_screener_matches fk_rails_dcf721a802; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_screener_matches
    ADD CONSTRAINT fk_rails_dcf721a802 FOREIGN KEY (saved_screener_id) REFERENCES public.saved_screeners(id);


--
-- Name: user_chart_preferences fk_rails_e04cbd6a99; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_chart_preferences
    ADD CONSTRAINT fk_rails_e04cbd6a99 FOREIGN KEY (asset_id) REFERENCES public.assets(id);


--
-- Name: arena_follows fk_rails_e2f8fcf056; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_follows
    ADD CONSTRAINT fk_rails_e2f8fcf056 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: arena_letters fk_rails_ebd9a7bec7; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_letters
    ADD CONSTRAINT fk_rails_ebd9a7bec7 FOREIGN KEY (arena_round_id) REFERENCES public.arena_rounds(id) ON DELETE CASCADE;


--
-- Name: oauth_access_tokens fk_rails_ee63f25419; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_access_tokens
    ADD CONSTRAINT fk_rails_ee63f25419 FOREIGN KEY (resource_owner_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: arena_settings_checks fk_rails_f042b05410; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_settings_checks
    ADD CONSTRAINT fk_rails_f042b05410 FOREIGN KEY (arena_backtest_id) REFERENCES public.arena_backtests(id) ON DELETE CASCADE;


--
-- Name: arena_trades fk_rails_f744737b71; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arena_trades
    ADD CONSTRAINT fk_rails_f744737b71 FOREIGN KEY (asset_id) REFERENCES public.assets(id);


--
-- PostgreSQL database dump complete
--

SET search_path TO "$user", public;

INSERT INTO "schema_migrations" (version) VALUES
('20270101160186'),
('20270101150179'),
('20270101090183'),
('20270101080183'),
('20270101070148'),
('20270101060148'),
('20270101040170'),
('20270101030170'),
('20270101010141'),
('20270101010133'),
('20270101000141'),
('20261231230141'),
('20261231220150'),
('20261231220136'),
('20261231220000'),
('20261231213719'),
('20261231211127'),
('20261231210127'),
('20261231200000'),
('20261231150000'),
('20261231090000'),
('20261228220000'),
('20261228100000'),
('20261228080000'),
('20261228054500'),
('20261228041000'),
('20261228030000'),
('20261228012000'),
('20261228010500'),
('20261228001000'),
('20261227235000'),
('20261227233000'),
('20261227220000'),
('20261227213000'),
('20261227190000'),
('20261227120000'),
('20261227100000'),
('20261226210100'),
('20261226210000'),
('20261225190000'),
('20261225110100'),
('20261225110000'),
('20261225040000'),
('20261224220000'),
('20261224210000'),
('20261224190000'),
('20261224170000'),
('20261224143000'),
('20261224133000'),
('20261224110000'),
('20261224070001'),
('20261224070000'),
('20261224040000'),
('20261224000000'),
('20261223230000'),
('20261223220000'),
('20261223203000'),
('20261223190000'),
('20261223170001'),
('20261223170000'),
('20261223140000'),
('20261223120000'),
('20261223110000'),
('20261223090000'),
('20261223080000'),
('20261223070000'),
('20261223060000'),
('20261223030000'),
('20261222230000'),
('20261222200001'),
('20261222200000'),
('20261222190000'),
('20261222180000'),
('20261222150000'),
('20261222140001'),
('20261222140000'),
('20261222000001'),
('20261222000000'),
('20261221224500'),
('20261221000001'),
('20261221000000'),
('20261220000001'),
('20261220000000'),
('20261204000001'),
('20261204000000'),
('20261202000001'),
('20261202000000'),
('20261129120000'),
('20261129000000'),
('20261121000000'),
('20261108170000'),
('20261108000003'),
('20261108000002'),
('20261108000001'),
('20261106000001'),
('20261101000001'),
('20261029000001'),
('20261028000001'),
('20261025000001'),
('20261024000001'),
('20260716000001'),
('20260714000001'),
('20260711000003'),
('20260711000002'),
('20260711000001'),
('20260709000001'),
('20260629000001'),
('20260625000001'),
('20260620000001'),
('20260607091845'),
('20260606000001'),
('20260603000004'),
('20260603000003'),
('20260603000002'),
('20260603000001'),
('20260601181415'),
('20260530204827'),
('20260524000001'),
('20260510000007'),
('20260510000006'),
('20260510000005'),
('20260510000004'),
('20260510000003'),
('20260510000002'),
('20260510000001'),
('20260508204224'),
('20260322000001'),
('20260321230511'),
('20260315000001'),
('20260314212032'),
('20260308000001'),
('20260307000001'),
('20260226000001'),
('20260222000003'),
('20260222000001'),
('20260214150430'),
('20260214150409'),
('20260214150340'),
('20260214150315'),
('20260214150217'),
('20260212212404'),
('20260212211840'),
('20260102200511'),
('20260102195550'),
('20251227200024'),
('20251227200020'),
('20251209205750'),
('20251209204338'),
('20251207161830'),
('20251101175903'),
('20250815182717'),
('20250815182714');

