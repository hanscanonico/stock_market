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
-- Name: bonds; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bonds (
    id bigint NOT NULL,
    symbol character varying NOT NULL,
    name character varying NOT NULL,
    description text,
    custom_name character varying,
    asset_values_count integer DEFAULT 0 NOT NULL,
    last_synced_at timestamp(6) without time zone,
    current_price numeric(10,4),
    current_price_date date,
    daily_change_percent numeric(10,2),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    currency character varying DEFAULT 'USD'::character varying NOT NULL
);


--
-- Name: commodities; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.commodities (
    id bigint NOT NULL,
    symbol character varying NOT NULL,
    name character varying NOT NULL,
    description text,
    custom_name character varying,
    asset_values_count integer DEFAULT 0 NOT NULL,
    last_synced_at timestamp(6) without time zone,
    current_price numeric(10,4),
    current_price_date date,
    daily_change_percent numeric(10,2),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    currency character varying DEFAULT 'USD'::character varying NOT NULL
);


--
-- Name: cryptos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cryptos (
    id bigint NOT NULL,
    symbol character varying NOT NULL,
    name character varying NOT NULL,
    description text,
    custom_name character varying,
    asset_values_count integer DEFAULT 0 NOT NULL,
    last_synced_at timestamp(6) without time zone,
    current_price numeric(10,4),
    current_price_date date,
    daily_change_percent numeric(10,2),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    currency character varying DEFAULT 'USD'::character varying NOT NULL
);


--
-- Name: etfs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.etfs (
    id bigint NOT NULL,
    symbol character varying NOT NULL,
    name character varying NOT NULL,
    description text,
    custom_name character varying,
    asset_values_count integer DEFAULT 0 NOT NULL,
    last_synced_at timestamp(6) without time zone,
    current_price numeric(10,4),
    current_price_date date,
    daily_change_percent numeric(10,2),
    currency character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: foreign_exchanges; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.foreign_exchanges (
    id bigint NOT NULL,
    symbol character varying NOT NULL,
    name character varying NOT NULL,
    description text,
    custom_name character varying,
    asset_values_count integer DEFAULT 0 NOT NULL,
    last_synced_at timestamp(6) without time zone,
    current_price numeric(10,4),
    current_price_date date,
    daily_change_percent numeric(10,2),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    currency character varying DEFAULT 'USD'::character varying NOT NULL,
    base_currency character varying,
    quote_currency character varying
);


--
-- Name: indexes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.indexes (
    id bigint NOT NULL,
    symbol character varying NOT NULL,
    name character varying NOT NULL,
    description text,
    custom_name character varying,
    asset_values_count integer DEFAULT 0 NOT NULL,
    last_synced_at timestamp(6) without time zone,
    current_price numeric(10,4),
    current_price_date date,
    daily_change_percent numeric(10,2),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    currency character varying DEFAULT 'USD'::character varying NOT NULL
);


--
-- Name: interest_rates; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.interest_rates (
    id bigint NOT NULL,
    symbol character varying NOT NULL,
    name character varying NOT NULL,
    description text,
    custom_name character varying,
    asset_values_count integer DEFAULT 0 NOT NULL,
    last_synced_at timestamp(6) without time zone,
    current_price numeric(10,4),
    current_price_date date,
    daily_change_percent numeric(10,2),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    currency character varying DEFAULT 'USD'::character varying NOT NULL
);


--
-- Name: stocks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stocks (
    id bigint NOT NULL,
    symbol character varying,
    name character varying,
    description text,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    custom_name character varying,
    asset_values_count integer DEFAULT 0 NOT NULL,
    last_synced_at timestamp(6) without time zone,
    current_price numeric(10,4),
    current_price_date date,
    daily_change_percent numeric(10,2),
    currency character varying DEFAULT 'USD'::character varying NOT NULL
);


--
-- Name: all_assets; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.all_assets AS
 SELECT stocks.id,
    'Assets::Stock'::text AS asset_type,
    stocks.symbol,
    stocks.name,
    stocks.custom_name,
    stocks.description,
    stocks.asset_values_count,
    stocks.last_synced_at,
    stocks.current_price,
    stocks.current_price_date,
    stocks.daily_change_percent,
    stocks.currency,
    stocks.created_at,
    stocks.updated_at
   FROM public.stocks
UNION ALL
 SELECT cryptos.id,
    'Assets::Crypto'::text AS asset_type,
    cryptos.symbol,
    cryptos.name,
    cryptos.custom_name,
    cryptos.description,
    cryptos.asset_values_count,
    cryptos.last_synced_at,
    cryptos.current_price,
    cryptos.current_price_date,
    cryptos.daily_change_percent,
    cryptos.currency,
    cryptos.created_at,
    cryptos.updated_at
   FROM public.cryptos
UNION ALL
 SELECT indexes.id,
    'Assets::Index'::text AS asset_type,
    indexes.symbol,
    indexes.name,
    indexes.custom_name,
    indexes.description,
    indexes.asset_values_count,
    indexes.last_synced_at,
    indexes.current_price,
    indexes.current_price_date,
    indexes.daily_change_percent,
    indexes.currency,
    indexes.created_at,
    indexes.updated_at
   FROM public.indexes
UNION ALL
 SELECT foreign_exchanges.id,
    'Assets::ForeignExchange'::text AS asset_type,
    foreign_exchanges.symbol,
    foreign_exchanges.name,
    foreign_exchanges.custom_name,
    foreign_exchanges.description,
    foreign_exchanges.asset_values_count,
    foreign_exchanges.last_synced_at,
    foreign_exchanges.current_price,
    foreign_exchanges.current_price_date,
    foreign_exchanges.daily_change_percent,
    foreign_exchanges.currency,
    foreign_exchanges.created_at,
    foreign_exchanges.updated_at
   FROM public.foreign_exchanges
UNION ALL
 SELECT commodities.id,
    'Assets::Commodity'::text AS asset_type,
    commodities.symbol,
    commodities.name,
    commodities.custom_name,
    commodities.description,
    commodities.asset_values_count,
    commodities.last_synced_at,
    commodities.current_price,
    commodities.current_price_date,
    commodities.daily_change_percent,
    commodities.currency,
    commodities.created_at,
    commodities.updated_at
   FROM public.commodities
UNION ALL
 SELECT interest_rates.id,
    'Assets::InterestRate'::text AS asset_type,
    interest_rates.symbol,
    interest_rates.name,
    interest_rates.custom_name,
    interest_rates.description,
    interest_rates.asset_values_count,
    interest_rates.last_synced_at,
    interest_rates.current_price,
    interest_rates.current_price_date,
    interest_rates.daily_change_percent,
    interest_rates.currency,
    interest_rates.created_at,
    interest_rates.updated_at
   FROM public.interest_rates
UNION ALL
 SELECT bonds.id,
    'Assets::Bond'::text AS asset_type,
    bonds.symbol,
    bonds.name,
    bonds.custom_name,
    bonds.description,
    bonds.asset_values_count,
    bonds.last_synced_at,
    bonds.current_price,
    bonds.current_price_date,
    bonds.daily_change_percent,
    bonds.currency,
    bonds.created_at,
    bonds.updated_at
   FROM public.bonds
UNION ALL
 SELECT etfs.id,
    'Assets::Etf'::text AS asset_type,
    etfs.symbol,
    etfs.name,
    etfs.custom_name,
    etfs.description,
    etfs.asset_values_count,
    etfs.last_synced_at,
    etfs.current_price,
    etfs.current_price_date,
    etfs.daily_change_percent,
    etfs.currency,
    etfs.created_at,
    etfs.updated_at
   FROM public.etfs;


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
-- Name: asset_values; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.asset_values (
    id bigint NOT NULL,
    date date,
    open numeric(10,4),
    high numeric(10,4),
    low numeric(10,4),
    close numeric(10,4),
    volume bigint,
    dividends numeric(10,4),
    stock_splits numeric(10,4),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    asset_type character varying NOT NULL,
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
-- Name: bonds_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.bonds_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: bonds_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.bonds_id_seq OWNED BY public.bonds.id;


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
-- Name: holdings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.holdings (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    asset_type character varying NOT NULL,
    asset_id bigint NOT NULL,
    shares numeric(18,8) NOT NULL,
    average_price numeric(14,4) NOT NULL,
    currency character varying DEFAULT 'USD'::character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: holdings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.holdings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: holdings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.holdings_id_seq OWNED BY public.holdings.id;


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
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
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
    locked_at timestamp(6) without time zone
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
    asset_type character varying NOT NULL,
    asset_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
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
-- Name: asset_values id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_values ALTER COLUMN id SET DEFAULT nextval('public.asset_values_id_seq'::regclass);


--
-- Name: bonds id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bonds ALTER COLUMN id SET DEFAULT nextval('public.bonds_id_seq'::regclass);


--
-- Name: commodities id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.commodities ALTER COLUMN id SET DEFAULT nextval('public.commodities_id_seq'::regclass);


--
-- Name: cryptos id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cryptos ALTER COLUMN id SET DEFAULT nextval('public.cryptos_id_seq'::regclass);


--
-- Name: etfs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etfs ALTER COLUMN id SET DEFAULT nextval('public.etfs_id_seq'::regclass);


--
-- Name: foreign_exchanges id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.foreign_exchanges ALTER COLUMN id SET DEFAULT nextval('public.foreign_exchanges_id_seq'::regclass);


--
-- Name: holdings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.holdings ALTER COLUMN id SET DEFAULT nextval('public.holdings_id_seq'::regclass);


--
-- Name: indexes id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.indexes ALTER COLUMN id SET DEFAULT nextval('public.indexes_id_seq'::regclass);


--
-- Name: interest_rates id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.interest_rates ALTER COLUMN id SET DEFAULT nextval('public.interest_rates_id_seq'::regclass);


--
-- Name: stocks id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stocks ALTER COLUMN id SET DEFAULT nextval('public.stocks_id_seq'::regclass);


--
-- Name: users id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- Name: watchlist_items id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.watchlist_items ALTER COLUMN id SET DEFAULT nextval('public.watchlist_items_id_seq'::regclass);


--
-- Name: ar_internal_metadata ar_internal_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ar_internal_metadata
    ADD CONSTRAINT ar_internal_metadata_pkey PRIMARY KEY (key);


--
-- Name: asset_values asset_values_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asset_values
    ADD CONSTRAINT asset_values_pkey PRIMARY KEY (id);


--
-- Name: bonds bonds_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bonds
    ADD CONSTRAINT bonds_pkey PRIMARY KEY (id);


--
-- Name: commodities commodities_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.commodities
    ADD CONSTRAINT commodities_pkey PRIMARY KEY (id);


--
-- Name: cryptos cryptos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cryptos
    ADD CONSTRAINT cryptos_pkey PRIMARY KEY (id);


--
-- Name: etfs etfs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etfs
    ADD CONSTRAINT etfs_pkey PRIMARY KEY (id);


--
-- Name: foreign_exchanges foreign_exchanges_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.foreign_exchanges
    ADD CONSTRAINT foreign_exchanges_pkey PRIMARY KEY (id);


--
-- Name: holdings holdings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.holdings
    ADD CONSTRAINT holdings_pkey PRIMARY KEY (id);


--
-- Name: indexes indexes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.indexes
    ADD CONSTRAINT indexes_pkey PRIMARY KEY (id);


--
-- Name: interest_rates interest_rates_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.interest_rates
    ADD CONSTRAINT interest_rates_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: stocks stocks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stocks
    ADD CONSTRAINT stocks_pkey PRIMARY KEY (id);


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
-- Name: index_asset_values_on_asset_type_and_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_asset_values_on_asset_type_and_asset_id ON public.asset_values USING btree (asset_type, asset_id);


--
-- Name: index_bonds_on_current_price_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_bonds_on_current_price_date ON public.bonds USING btree (current_price_date);


--
-- Name: index_bonds_on_last_synced_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_bonds_on_last_synced_at ON public.bonds USING btree (last_synced_at);


--
-- Name: index_bonds_on_lower_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_bonds_on_lower_name ON public.bonds USING btree (lower((name)::text));


--
-- Name: index_bonds_on_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_bonds_on_symbol ON public.bonds USING btree (symbol);


--
-- Name: index_commodities_on_current_price_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_commodities_on_current_price_date ON public.commodities USING btree (current_price_date);


--
-- Name: index_commodities_on_last_synced_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_commodities_on_last_synced_at ON public.commodities USING btree (last_synced_at);


--
-- Name: index_commodities_on_lower_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_commodities_on_lower_name ON public.commodities USING btree (lower((name)::text));


--
-- Name: index_commodities_on_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_commodities_on_symbol ON public.commodities USING btree (symbol);


--
-- Name: index_cryptos_on_current_price_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_cryptos_on_current_price_date ON public.cryptos USING btree (current_price_date);


--
-- Name: index_cryptos_on_last_synced_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_cryptos_on_last_synced_at ON public.cryptos USING btree (last_synced_at);


--
-- Name: index_cryptos_on_lower_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_cryptos_on_lower_name ON public.cryptos USING btree (lower((name)::text));


--
-- Name: index_cryptos_on_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_cryptos_on_symbol ON public.cryptos USING btree (symbol);


--
-- Name: index_etfs_on_current_price_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_etfs_on_current_price_date ON public.etfs USING btree (current_price_date);


--
-- Name: index_etfs_on_last_synced_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_etfs_on_last_synced_at ON public.etfs USING btree (last_synced_at);


--
-- Name: index_etfs_on_lower_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_etfs_on_lower_name ON public.etfs USING btree (lower((name)::text));


--
-- Name: index_etfs_on_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_etfs_on_symbol ON public.etfs USING btree (symbol);


--
-- Name: index_foreign_exchanges_on_base_currency; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_foreign_exchanges_on_base_currency ON public.foreign_exchanges USING btree (base_currency);


--
-- Name: index_foreign_exchanges_on_current_price_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_foreign_exchanges_on_current_price_date ON public.foreign_exchanges USING btree (current_price_date);


--
-- Name: index_foreign_exchanges_on_last_synced_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_foreign_exchanges_on_last_synced_at ON public.foreign_exchanges USING btree (last_synced_at);


--
-- Name: index_foreign_exchanges_on_lower_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_foreign_exchanges_on_lower_name ON public.foreign_exchanges USING btree (lower((name)::text));


--
-- Name: index_foreign_exchanges_on_quote_currency; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_foreign_exchanges_on_quote_currency ON public.foreign_exchanges USING btree (quote_currency);


--
-- Name: index_foreign_exchanges_on_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_foreign_exchanges_on_symbol ON public.foreign_exchanges USING btree (symbol);


--
-- Name: index_holdings_on_asset_type_and_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_holdings_on_asset_type_and_asset_id ON public.holdings USING btree (asset_type, asset_id);


--
-- Name: index_holdings_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_holdings_on_user_id ON public.holdings USING btree (user_id);


--
-- Name: index_holdings_on_user_id_and_asset_type_and_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_holdings_on_user_id_and_asset_type_and_asset_id ON public.holdings USING btree (user_id, asset_type, asset_id);


--
-- Name: index_indexes_on_current_price_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_indexes_on_current_price_date ON public.indexes USING btree (current_price_date);


--
-- Name: index_indexes_on_last_synced_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_indexes_on_last_synced_at ON public.indexes USING btree (last_synced_at);


--
-- Name: index_indexes_on_lower_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_indexes_on_lower_name ON public.indexes USING btree (lower((name)::text));


--
-- Name: index_indexes_on_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_indexes_on_symbol ON public.indexes USING btree (symbol);


--
-- Name: index_interest_rates_on_current_price_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_interest_rates_on_current_price_date ON public.interest_rates USING btree (current_price_date);


--
-- Name: index_interest_rates_on_last_synced_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_interest_rates_on_last_synced_at ON public.interest_rates USING btree (last_synced_at);


--
-- Name: index_interest_rates_on_lower_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_interest_rates_on_lower_name ON public.interest_rates USING btree (lower((name)::text));


--
-- Name: index_interest_rates_on_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_interest_rates_on_symbol ON public.interest_rates USING btree (symbol);


--
-- Name: index_stock_values_on_asset_and_date; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_stock_values_on_asset_and_date ON public.asset_values USING btree (asset_type, asset_id, date);


--
-- Name: index_stocks_on_current_price_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_stocks_on_current_price_date ON public.stocks USING btree (current_price_date);


--
-- Name: index_stocks_on_last_synced_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_stocks_on_last_synced_at ON public.stocks USING btree (last_synced_at);


--
-- Name: index_stocks_on_lower_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_stocks_on_lower_name ON public.stocks USING btree (lower((name)::text));


--
-- Name: index_stocks_on_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_stocks_on_symbol ON public.stocks USING btree (symbol);


--
-- Name: index_users_on_email; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_email ON public.users USING btree (email);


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
-- Name: index_watchlist_items_on_asset_type_and_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_watchlist_items_on_asset_type_and_asset_id ON public.watchlist_items USING btree (asset_type, asset_id);


--
-- Name: index_watchlist_items_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_watchlist_items_on_user_id ON public.watchlist_items USING btree (user_id);


--
-- Name: index_watchlist_items_on_user_id_and_asset_type_and_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_watchlist_items_on_user_id_and_asset_type_and_asset_id ON public.watchlist_items USING btree (user_id, asset_type, asset_id);


--
-- Name: watchlist_items fk_rails_077cf8f283; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.watchlist_items
    ADD CONSTRAINT fk_rails_077cf8f283 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: holdings fk_rails_b5f25ff569; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.holdings
    ADD CONSTRAINT fk_rails_b5f25ff569 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- PostgreSQL database dump complete
--

SET search_path TO "$user", public;

INSERT INTO "schema_migrations" (version) VALUES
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

