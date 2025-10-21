--
-- PostgreSQL database dump
--

\restrict 2zZnz7cM7r5HfbnVzPGp0hZgMRsXnV2hIV9SbbFbLen9Gksb2tKeM0jTfcAID7t

-- Dumped from database version 15.14 (Debian 15.14-1.pgdg13+1)
-- Dumped by pg_dump version 15.14 (Debian 15.14-1.pgdg13+1)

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
-- Name: public; Type: SCHEMA; Schema: -; Owner: pg_database_owner
--

CREATE SCHEMA public;


ALTER SCHEMA public OWNER TO pg_database_owner;

--
-- Name: SCHEMA public; Type: COMMENT; Schema: -; Owner: pg_database_owner
--

COMMENT ON SCHEMA public IS 'standard public schema';


--
-- Name: add_order_for_client(character varying, character varying, numeric, integer); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.add_order_for_client(IN client_name character varying, IN product_name character varying, IN product_price numeric, IN quantity integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_client_id INT;
    v_product_id INT;
BEGIN
    -- 🔹 Step 1: Check if client exists
    SELECT client_id INTO v_client_id
    FROM Clients
    WHERE Clients.name = client_name
    LIMIT 1;

    IF v_client_id IS NULL THEN
        RAISE EXCEPTION 'Client "%" does not exist in Clients table.', client_name;
    END IF;

    -- 🔹 Step 2: Check if product (name + price) exists
    SELECT product_id INTO v_product_id
    FROM ProductCatalog
    WHERE ProductCatalog.name = product_name
      AND ProductCatalog.price = product_price  -- Use the original parameter name
    LIMIT 1;

    IF v_product_id IS NULL THEN
        INSERT INTO ProductCatalog (name, price)
        VALUES (product_name, product_price)  -- Use the original parameter name
        RETURNING product_id INTO v_product_id;
    END IF;

    -- 🔹 Step 3: Insert the order into Products
    INSERT INTO Products (client_id, product_id, quantity, production_date, status)
    VALUES (v_client_id, v_product_id, quantity, CURRENT_DATE, 'not_delivered');
END;
$$;


ALTER PROCEDURE public.add_order_for_client(IN client_name character varying, IN product_name character varying, IN product_price numeric, IN quantity integer) OWNER TO postgres;

--
-- Name: audit_trigger_function(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.audit_trigger_function() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO audit_log (table_name, operation, old_data, new_data, changed_by)
    VALUES (
        TG_TABLE_NAME,
        TG_OP,
        CASE WHEN TG_OP = 'DELETE' THEN to_jsonb(OLD) ELSE NULL END,
        CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN to_jsonb(NEW) ELSE NULL END,
        current_user
    );
    
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;


ALTER FUNCTION public.audit_trigger_function() OWNER TO postgres;

--
-- Name: count_expected_hours(integer, integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.count_expected_hours(p_year integer, p_month integer) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_days INTEGER;
    v_total_hours INTEGER := 0;
    v_day DATE;
    v_weekday INTEGER;
BEGIN
    -- Get days in month
    v_days := EXTRACT(DAY FROM (DATE(p_year || '-' || LPAD(p_month::TEXT, 2, '0') || '-01') + INTERVAL '1 month - 1 day'));
    
    FOR i IN 1..v_days LOOP
        v_day := DATE(p_year || '-' || LPAD(p_month::TEXT, 2, '0') || '-' || LPAD(i::TEXT, 2, '0'));
        v_weekday := EXTRACT(DOW FROM v_day); -- 0=Sun, 1=Mon, ..., 6=Sat
        
        IF v_weekday BETWEEN 1 AND 5 THEN -- Mon-Fri
            v_total_hours := v_total_hours + 8;
        ELSIF v_weekday = 6 THEN -- Sat
            v_total_hours := v_total_hours + 6;
        END IF;
    END LOOP;
    
    RETURN v_total_hours;
END;
$$;


ALTER FUNCTION public.count_expected_hours(p_year integer, p_month integer) OWNER TO postgres;

--
-- Name: get_client_balance(integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.get_client_balance(p_client_id integer) RETURNS numeric
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_balance DECIMAL(10,2);
BEGIN
    SELECT balance_owed INTO v_balance
    FROM client_balance
    WHERE client_id = p_client_id;
    
    RETURN COALESCE(v_balance, 0);
END;
$$;


ALTER FUNCTION public.get_client_balance(p_client_id integer) OWNER TO postgres;

--
-- Name: get_client_products(character varying); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.get_client_products(client_name character varying) RETURNS TABLE(product_name character varying, price numeric, quantity integer, production_date date, status character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- Check if client exists
    IF NOT EXISTS (SELECT 1 FROM Clients WHERE name = client_name) THEN
        RAISE EXCEPTION 'Client "%" does not exist in Clients table.', client_name;
    END IF;

    -- Return all products for the client
    RETURN QUERY
    SELECT 
        pc.name::VARCHAR(100) AS product_name,
        pc.price,
        p.quantity,
        p.production_date,
        p.status::VARCHAR(20)
    FROM Clients c
    JOIN Products p ON c.client_id = p.client_id
    JOIN ProductCatalog pc ON p.product_id = pc.product_id
    WHERE c.name = client_name
    ORDER BY p.production_date DESC, pc.name;
END;
$$;


ALTER FUNCTION public.get_client_products(client_name character varying) OWNER TO postgres;

--
-- Name: get_employee_earnings(integer, date, date); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.get_employee_earnings(p_employee_id integer, p_start_date date, p_end_date date) RETURNS numeric
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_earnings DECIMAL(10,2);
BEGIN
    SELECT SUM(wh.worked_hours * e.hour_price)
    INTO v_earnings
    FROM WorkHistory wh
    JOIN Employees e ON wh.employee_id = e.employee_id
    WHERE wh.employee_id = p_employee_id
    AND wh.work_date BETWEEN p_start_date AND p_end_date;
    
    RETURN COALESCE(v_earnings, 0);
END;
$$;


ALTER FUNCTION public.get_employee_earnings(p_employee_id integer, p_start_date date, p_end_date date) OWNER TO postgres;

--
-- Name: get_overdue_deliveries_count(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.get_overdue_deliveries_count() RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_count INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM Products
    WHERE status = 'not_delivered' 
    AND production_date < CURRENT_DATE - INTERVAL '7 days';
    
    RETURN v_count;
END;
$$;


ALTER FUNCTION public.get_overdue_deliveries_count() OWNER TO postgres;

--
-- Name: insert_work_history_proc(character varying, numeric, date); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.insert_work_history_proc(IN p_employee_name character varying, IN p_worked_hours numeric, IN p_work_date date)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_employee_id INTEGER;
    v_existing_record_count INTEGER;
BEGIN
    -- Check if employee exists and get their ID
    SELECT employee_id 
    INTO v_employee_id
    FROM Employees 
    WHERE name = p_employee_name;
    
    -- If employee doesn't exist, raise an error
    IF v_employee_id IS NULL THEN
        RAISE EXCEPTION 'Employee with name "%" does not exist', p_employee_name;
    END IF;
    
    -- Debug: Check if record already exists
    SELECT COUNT(*) 
    INTO v_existing_record_count
    FROM WorkHistory 
    WHERE employee_id = v_employee_id AND work_date = p_work_date;
    
    RAISE NOTICE 'Employee ID found: %, Existing records for this date: %', v_employee_id, v_existing_record_count;
    
    -- Check if record already exists before attempting insert
    IF v_existing_record_count > 0 THEN
        RAISE EXCEPTION 'Work history record already exists for employee "%" (ID: %) on date %', p_employee_name, v_employee_id, p_work_date;
    END IF;
    
    -- Insert work history record
    INSERT INTO WorkHistory (employee_id, work_date, worked_hours)
    VALUES (v_employee_id, p_work_date, p_worked_hours);
    
    RAISE NOTICE 'Work history record inserted successfully for employee: % (ID: %)', p_employee_name, v_employee_id;
    
EXCEPTION
    WHEN unique_violation THEN
        RAISE EXCEPTION 'Unique constraint violation: Work history record already exists for employee "%" (ID: %) on date %', p_employee_name, v_employee_id, p_work_date;
    WHEN OTHERS THEN
        RAISE EXCEPTION 'An error occurred: %', SQLERRM;
END;
$$;


ALTER PROCEDURE public.insert_work_history_proc(IN p_employee_name character varying, IN p_worked_hours numeric, IN p_work_date date) OWNER TO postgres;

--
-- Name: mark_as_delivered(integer[]); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.mark_as_delivered(IN p_product_ids integer[])
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_count INTEGER;
BEGIN
    UPDATE Products 
    SET status = 'delivered'
    WHERE id = ANY(p_product_ids) AND status = 'not_delivered';
    
    GET DIAGNOSTICS v_count = ROW_COUNT;
    RAISE NOTICE 'Marked % products as delivered', v_count;
END;
$$;


ALTER PROCEDURE public.mark_as_delivered(IN p_product_ids integer[]) OWNER TO postgres;

--
-- Name: notify_delivery_status_change(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.notify_delivery_status_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.status = 'delivered' AND OLD.status = 'not_delivered' THEN
        RAISE NOTICE 'Product ID % has been delivered to client %', NEW.id, NEW.client_id;
    END IF;
    
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.notify_delivery_status_change() OWNER TO postgres;

--
-- Name: record_payment(character varying, numeric, date); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.record_payment(IN p_client_phone character varying, IN p_amount numeric, IN p_payment_date date DEFAULT CURRENT_DATE)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_client_id INTEGER;
BEGIN
    -- Get client ID
    SELECT client_id INTO v_client_id
    FROM Clients WHERE phone = p_client_phone;
    
    IF v_client_id IS NULL THEN
        RAISE EXCEPTION 'Client with phone % not found', p_client_phone;
    END IF;
    
    -- Insert payment
    INSERT INTO Payments (client_id, payment_date, amount)
    VALUES (v_client_id, p_payment_date, p_amount);
    
    RAISE NOTICE 'Payment of % recorded for client %', p_amount, p_client_phone;
    
EXCEPTION
    WHEN unique_violation THEN
        RAISE EXCEPTION 'Payment already exists for client % on date %', p_client_phone, p_payment_date;
END;
$$;


ALTER PROCEDURE public.record_payment(IN p_client_phone character varying, IN p_amount numeric, IN p_payment_date date) OWNER TO postgres;

--
-- Name: validate_employee_salary_fields(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.validate_employee_salary_fields() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- Validate employee_type is either 'hourly' or 'monthly'
    IF NEW.employee_type NOT IN ('hourly', 'monthly') THEN
        RAISE EXCEPTION 'employee_type must be either "hourly" or "monthly"';
    END IF;

    -- For 'hourly' type: hour_price must be positive and NOT NULL, monthly_salary must be NULL
    IF NEW.employee_type = 'hourly' THEN
        IF NEW.hour_price IS NULL OR NEW.hour_price <= 0 THEN
            RAISE EXCEPTION 'hour_price must be a positive number (not NULL) for hourly employees';
        END IF;
        IF NEW.monthly_salary IS NOT NULL THEN
            RAISE EXCEPTION 'monthly_salary must be NULL for hourly employees';
        END IF;
    -- For 'monthly' type: monthly_salary must be positive and NOT NULL, hour_price must be NULL
    ELSIF NEW.employee_type = 'monthly' THEN
        IF NEW.monthly_salary IS NULL OR NEW.monthly_salary <= 0 THEN
            RAISE EXCEPTION 'monthly_salary must be a positive number (not NULL) for monthly employees';
        END IF;
        IF NEW.hour_price IS NOT NULL THEN
            RAISE EXCEPTION 'hour_price must be NULL for monthly employees';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;


ALTER FUNCTION public.validate_employee_salary_fields() OWNER TO postgres;

--
-- Name: validate_work_hours(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.validate_work_hours() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.worked_hours < 0 OR NEW.worked_hours > 24 THEN
        RAISE EXCEPTION 'Invalid work hours: %. Must be between 0 and 24', NEW.worked_hours;
    END IF;
    
    IF NEW.work_date > CURRENT_DATE THEN
        RAISE EXCEPTION 'Cannot log work hours for future date: %', NEW.work_date;
    END IF;
    
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.validate_work_hours() OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: audit_log; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.audit_log (
    id integer NOT NULL,
    table_name character varying(50),
    operation character varying(10),
    old_data jsonb,
    new_data jsonb,
    changed_by character varying(100),
    changed_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.audit_log OWNER TO postgres;

--
-- Name: audit_log_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.audit_log_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.audit_log_id_seq OWNER TO postgres;

--
-- Name: audit_log_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.audit_log_id_seq OWNED BY public.audit_log.id;


--
-- Name: clients; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.clients (
    client_id integer NOT NULL,
    phone character varying(20) NOT NULL,
    name character varying(100) NOT NULL
);


ALTER TABLE public.clients OWNER TO postgres;

--
-- Name: payments; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.payments (
    id integer NOT NULL,
    client_id integer NOT NULL,
    payment_date date NOT NULL,
    amount numeric(10,2) NOT NULL
);


ALTER TABLE public.payments OWNER TO postgres;

--
-- Name: productcatalog; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.productcatalog (
    product_id integer NOT NULL,
    name character varying(100) NOT NULL,
    price numeric(10,2) NOT NULL
);


ALTER TABLE public.productcatalog OWNER TO postgres;

--
-- Name: products; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.products (
    id integer NOT NULL,
    client_id integer,
    product_id integer,
    quantity integer DEFAULT 1,
    production_date date NOT NULL,
    status character varying(20) DEFAULT 'non livree'::character varying
);


ALTER TABLE public.products OWNER TO postgres;

--
-- Name: client_balance; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.client_balance AS
 WITH order_totals AS (
         SELECT p.client_id,
            sum((pc.price * (p.quantity)::numeric)) AS total_orders
           FROM (public.products p
             JOIN public.productcatalog pc ON ((p.product_id = pc.product_id)))
          GROUP BY p.client_id
        ), payment_totals AS (
         SELECT payments.client_id,
            sum(payments.amount) AS total_payments
           FROM public.payments
          GROUP BY payments.client_id
        )
 SELECT c.client_id,
    c.name,
    c.phone,
    COALESCE(ot.total_orders, (0)::numeric) AS total_orders,
    COALESCE(pt.total_payments, (0)::numeric) AS total_payments,
    (COALESCE(ot.total_orders, (0)::numeric) - COALESCE(pt.total_payments, (0)::numeric)) AS balance_owed
   FROM ((public.clients c
     LEFT JOIN order_totals ot ON ((c.client_id = ot.client_id)))
     LEFT JOIN payment_totals pt ON ((c.client_id = pt.client_id)));


ALTER TABLE public.client_balance OWNER TO postgres;

--
-- Name: clients_client_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.clients_client_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.clients_client_id_seq OWNER TO postgres;

--
-- Name: clients_client_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.clients_client_id_seq OWNED BY public.clients.client_id;


--
-- Name: employees; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.employees (
    employee_id integer NOT NULL,
    phone character varying(20) NOT NULL,
    name character varying(100) NOT NULL,
    hour_price numeric(10,2),
    employee_type character varying(10) DEFAULT 'monthly'::character varying NOT NULL,
    monthly_salary numeric(10,2)
);


ALTER TABLE public.employees OWNER TO postgres;

--
-- Name: workhistory; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.workhistory (
    id integer NOT NULL,
    employee_id integer,
    work_date date NOT NULL,
    worked_hours numeric(6,2) NOT NULL
);


ALTER TABLE public.workhistory OWNER TO postgres;

--
-- Name: employee_monthly_earnings; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.employee_monthly_earnings AS
 SELECT e.employee_id,
    e.name,
    e.phone,
    date_trunc('month'::text, (wh.work_date)::timestamp with time zone) AS work_month,
    sum(wh.worked_hours) AS total_hours,
    e.hour_price,
    sum((wh.worked_hours * e.hour_price)) AS monthly_earnings
   FROM (public.employees e
     JOIN public.workhistory wh ON ((e.employee_id = wh.employee_id)))
  GROUP BY e.employee_id, e.name, e.phone, e.hour_price, (date_trunc('month'::text, (wh.work_date)::timestamp with time zone));


ALTER TABLE public.employee_monthly_earnings OWNER TO postgres;

--
-- Name: employees_employee_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.employees_employee_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.employees_employee_id_seq OWNER TO postgres;

--
-- Name: employees_employee_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.employees_employee_id_seq OWNED BY public.employees.employee_id;


--
-- Name: payments_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.payments_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.payments_id_seq OWNER TO postgres;

--
-- Name: payments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.payments_id_seq OWNED BY public.payments.id;


--
-- Name: product_delivery_status; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.product_delivery_status AS
 SELECT p.id,
    c.name AS client_name,
    c.phone AS client_phone,
    pc.name AS product_name,
    p.quantity,
    (pc.price * (p.quantity)::numeric) AS order_value,
    p.production_date,
    p.status,
        CASE
            WHEN (((p.status)::text = 'not_delivered'::text) AND (p.production_date < (CURRENT_DATE - '7 days'::interval))) THEN 'OVERDUE'::text
            ELSE 'ON_TIME'::text
        END AS delivery_urgency
   FROM ((public.products p
     JOIN public.clients c ON ((p.client_id = c.client_id)))
     JOIN public.productcatalog pc ON ((p.product_id = pc.product_id)));


ALTER TABLE public.product_delivery_status OWNER TO postgres;

--
-- Name: productcatalog_product_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.productcatalog_product_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.productcatalog_product_id_seq OWNER TO postgres;

--
-- Name: productcatalog_product_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.productcatalog_product_id_seq OWNED BY public.productcatalog.product_id;


--
-- Name: products_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.products_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.products_id_seq OWNER TO postgres;

--
-- Name: products_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.products_id_seq OWNED BY public.products.id;


--
-- Name: workhistory_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.workhistory_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.workhistory_id_seq OWNER TO postgres;

--
-- Name: workhistory_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.workhistory_id_seq OWNED BY public.workhistory.id;


--
-- Name: audit_log id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.audit_log ALTER COLUMN id SET DEFAULT nextval('public.audit_log_id_seq'::regclass);


--
-- Name: clients client_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.clients ALTER COLUMN client_id SET DEFAULT nextval('public.clients_client_id_seq'::regclass);


--
-- Name: employees employee_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.employees ALTER COLUMN employee_id SET DEFAULT nextval('public.employees_employee_id_seq'::regclass);


--
-- Name: payments id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments ALTER COLUMN id SET DEFAULT nextval('public.payments_id_seq'::regclass);


--
-- Name: productcatalog product_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.productcatalog ALTER COLUMN product_id SET DEFAULT nextval('public.productcatalog_product_id_seq'::regclass);


--
-- Name: products id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products ALTER COLUMN id SET DEFAULT nextval('public.products_id_seq'::regclass);


--
-- Name: workhistory id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.workhistory ALTER COLUMN id SET DEFAULT nextval('public.workhistory_id_seq'::regclass);


--
-- Name: audit_log audit_log_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.audit_log
    ADD CONSTRAINT audit_log_pkey PRIMARY KEY (id);


--
-- Name: clients clients_phone_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.clients
    ADD CONSTRAINT clients_phone_key UNIQUE (phone);


--
-- Name: clients clients_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.clients
    ADD CONSTRAINT clients_pkey PRIMARY KEY (client_id);


--
-- Name: employees employees_phone_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.employees
    ADD CONSTRAINT employees_phone_key UNIQUE (phone);


--
-- Name: employees employees_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.employees
    ADD CONSTRAINT employees_pkey PRIMARY KEY (employee_id);


--
-- Name: payments payments_client_id_payment_date_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_client_id_payment_date_key UNIQUE (client_id, payment_date);


--
-- Name: payments payments_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_pkey PRIMARY KEY (id);


--
-- Name: productcatalog productcatalog_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.productcatalog
    ADD CONSTRAINT productcatalog_pkey PRIMARY KEY (product_id);


--
-- Name: products products_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_pkey PRIMARY KEY (id);


--
-- Name: workhistory workhistory_employee_id_work_date_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.workhistory
    ADD CONSTRAINT workhistory_employee_id_work_date_key UNIQUE (employee_id, work_date);


--
-- Name: workhistory workhistory_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.workhistory
    ADD CONSTRAINT workhistory_pkey PRIMARY KEY (id);


--
-- Name: idx_payments_client_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_payments_client_id ON public.payments USING btree (client_id);


--
-- Name: idx_products_client_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_products_client_id ON public.products USING btree (client_id);


--
-- Name: idx_workhistory_employee_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_workhistory_employee_id ON public.workhistory USING btree (employee_id);


--
-- Name: products delivery_notification_trigger; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER delivery_notification_trigger AFTER UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION public.notify_delivery_status_change();


--
-- Name: payments payments_audit_trigger; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER payments_audit_trigger AFTER INSERT OR DELETE OR UPDATE ON public.payments FOR EACH ROW EXECUTE FUNCTION public.audit_trigger_function();


--
-- Name: products products_audit_trigger; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER products_audit_trigger AFTER INSERT OR DELETE OR UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION public.audit_trigger_function();


--
-- Name: employees trg_validate_employee_salary_fields; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_validate_employee_salary_fields BEFORE INSERT OR UPDATE ON public.employees FOR EACH ROW EXECUTE FUNCTION public.validate_employee_salary_fields();


--
-- Name: workhistory work_hours_validation_trigger; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER work_hours_validation_trigger BEFORE INSERT OR UPDATE ON public.workhistory FOR EACH ROW EXECUTE FUNCTION public.validate_work_hours();


--
-- Name: payments payments_client_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_client_id_fkey FOREIGN KEY (client_id) REFERENCES public.clients(client_id);


--
-- Name: products products_client_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_client_id_fkey FOREIGN KEY (client_id) REFERENCES public.clients(client_id);


--
-- Name: products products_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.productcatalog(product_id);


--
-- Name: workhistory workhistory_employee_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.workhistory
    ADD CONSTRAINT workhistory_employee_id_fkey FOREIGN KEY (employee_id) REFERENCES public.employees(employee_id);


--
-- PostgreSQL database dump complete
--

\unrestrict 2zZnz7cM7r5HfbnVzPGp0hZgMRsXnV2hIV9SbbFbLen9Gksb2tKeM0jTfcAID7t

