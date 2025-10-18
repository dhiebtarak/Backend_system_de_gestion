--
-- PostgreSQL database dump
--

\restrict o53iB2Rf2bgeJYvfQ0YNU6Jj3B0BTIPq4RWEP61qlNxFQxTR9Pxfp3gRAEjgezY

-- Dumped from database version 17.6
-- Dumped by pg_dump version 17.6

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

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


ALTER SEQUENCE public.audit_log_id_seq OWNER TO postgres;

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
    client_id integer NOT NULL,
    product_id integer NOT NULL,
    quantity integer DEFAULT 1,
    production_date date NOT NULL,
    status character varying(20) DEFAULT 'Non livrée'::character varying NOT NULL
);


ALTER TABLE public.products OWNER TO postgres;

--
-- Name: client_balance; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.client_balance AS
 SELECT c.client_id,
    c.name,
    c.phone,
    COALESCE(sum((pc.price * (p.quantity)::numeric)), (0)::numeric) AS total_orders,
    COALESCE(sum(pay.amount), (0)::numeric) AS total_payments,
    (COALESCE(sum((pc.price * (p.quantity)::numeric)), (0)::numeric) - COALESCE(sum(pay.amount), (0)::numeric)) AS balance_owed
   FROM (((public.clients c
     LEFT JOIN public.products p ON ((c.client_id = p.client_id)))
     LEFT JOIN public.productcatalog pc ON ((p.product_id = pc.product_id)))
     LEFT JOIN public.payments pay ON ((c.client_id = pay.client_id)))
  GROUP BY c.client_id, c.name, c.phone;


ALTER VIEW public.client_balance OWNER TO postgres;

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


ALTER SEQUENCE public.clients_client_id_seq OWNER TO postgres;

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
    hour_price numeric(10,2) NOT NULL
);


ALTER TABLE public.employees OWNER TO postgres;

--
-- Name: workhistory; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.workhistory (
    id integer NOT NULL,
    employee_id integer NOT NULL,
    work_date date NOT NULL,
    worked_hours numeric(6,2)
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


ALTER VIEW public.employee_monthly_earnings OWNER TO postgres;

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


ALTER SEQUENCE public.employees_employee_id_seq OWNER TO postgres;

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


ALTER SEQUENCE public.payments_id_seq OWNER TO postgres;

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


ALTER VIEW public.product_delivery_status OWNER TO postgres;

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


ALTER SEQUENCE public.productcatalog_product_id_seq OWNER TO postgres;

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


ALTER SEQUENCE public.products_id_seq OWNER TO postgres;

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


ALTER SEQUENCE public.workhistory_id_seq OWNER TO postgres;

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
-- Data for Name: audit_log; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.audit_log (id, table_name, operation, old_data, new_data, changed_by, changed_at) FROM stdin;
1	products	DELETE	{"id": 1, "status": "delivered", "quantity": 1, "client_id": 1, "product_id": 1, "production_date": "2025-09-01"}	\N	postgres	2025-09-18 03:08:11.049332
2	products	DELETE	{"id": 2, "status": "not_delivered", "quantity": 5, "client_id": 1, "product_id": 2, "production_date": "2025-09-02"}	\N	postgres	2025-09-18 03:08:11.049332
3	products	DELETE	{"id": 6, "status": "not_delivered", "quantity": 1, "client_id": 1, "product_id": 9, "production_date": "2025-09-13"}	\N	postgres	2025-09-18 03:08:11.049332
4	products	DELETE	{"id": 7, "status": "not_delivered", "quantity": 1, "client_id": 1, "product_id": 9, "production_date": "2025-09-13"}	\N	postgres	2025-09-18 03:08:11.049332
5	payments	DELETE	{"id": 1, "amount": 1200.00, "client_id": 1, "payment_date": "2025-09-05"}	\N	postgres	2025-09-18 03:08:11.049332
6	payments	INSERT	\N	{"id": 5, "amount": 500.00, "client_id": 2, "payment_date": "2025-09-05"}	postgres	2025-09-19 17:52:58.058765
7	payments	UPDATE	\N	{"id": 5, "amount": 1500.00, "client_id": 2, "payment_date": "2025-09-05"}	postgres	2025-09-19 17:59:57.44394
8	payments	UPDATE	\N	{"id": 5, "amount": 1500.00, "client_id": 2, "payment_date": "2025-09-10"}	postgres	2025-09-19 18:01:13.649653
9	payments	UPDATE	\N	{"id": 5, "amount": 1500.00, "client_id": 2, "payment_date": "2025-09-10"}	postgres	2025-09-19 18:02:12.441504
10	payments	DELETE	{"id": 5, "amount": 1500.00, "client_id": 2, "payment_date": "2025-09-10"}	\N	postgres	2025-09-19 18:02:53.353601
11	products	INSERT	\N	{"id": 8, "status": "not_delivered", "quantity": 2, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-19 18:24:34.536554
12	products	INSERT	\N	{"id": 9, "status": "not_delivered", "quantity": 1, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-19 18:24:45.590379
13	products	INSERT	\N	{"id": 10, "status": "not_delivered", "quantity": 1, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 01:27:27.893623
14	products	INSERT	\N	{"id": 11, "status": "not_delivered", "quantity": 1, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 01:53:38.937994
15	products	INSERT	\N	{"id": 12, "status": "not_delivered", "quantity": 3, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 01:54:14.19492
16	products	INSERT	\N	{"id": 13, "status": "not_delivered", "quantity": 1, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 01:54:52.134503
17	products	UPDATE	\N	{"id": 9, "status": "not_delivered", "quantity": null, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 01:55:07.024367
18	products	UPDATE	\N	{"id": 9, "status": "not_delivered", "quantity": null, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 01:56:42.530837
19	products	UPDATE	\N	{"id": 9, "status": "not_delivered", "quantity": 10, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 01:57:12.501862
20	products	UPDATE	\N	{"id": 9, "status": "not_delivered", "quantity": 0, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 01:57:19.829485
21	products	UPDATE	\N	{"id": 9, "status": "not_delivered", "quantity": 0, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 01:57:35.388672
22	products	UPDATE	\N	{"id": 9, "status": "not_delivered", "quantity": 0, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 01:58:03.028953
23	products	UPDATE	\N	{"id": 9, "status": "not_delivered", "quantity": 1, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 02:13:31.09749
24	products	UPDATE	\N	{"id": 9, "status": "not_delivered", "quantity": 1, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-20 02:14:06.884849
25	products	DELETE	{"id": 9, "status": "not_delivered", "quantity": 1, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	\N	postgres	2025-09-20 02:15:07.620208
26	payments	INSERT	\N	{"id": 8, "amount": 500.00, "client_id": 2, "payment_date": "2025-09-19"}	postgres	2025-09-20 02:17:46.183688
27	payments	UPDATE	\N	{"id": 2, "amount": 1500.00, "client_id": 2, "payment_date": "2025-09-10"}	postgres	2025-09-20 02:18:59.840869
28	payments	DELETE	{"id": 2, "amount": 1500.00, "client_id": 2, "payment_date": "2025-09-10"}	\N	postgres	2025-09-20 02:19:17.582362
29	payments	INSERT	\N	{"id": 11, "amount": 500.00, "client_id": 2, "payment_date": "2025-09-01"}	postgres	2025-09-20 02:21:29.550846
30	payments	UPDATE	\N	{"id": 11, "amount": 5000.00, "client_id": 2, "payment_date": "2025-09-01"}	postgres	2025-09-20 02:22:04.776766
31	payments	INSERT	\N	{"id": 12, "amount": 500.00, "client_id": 2, "payment_date": "2025-09-02"}	postgres	2025-09-20 02:23:28.827845
32	payments	INSERT	\N	{"id": 13, "amount": 500.00, "client_id": 2, "payment_date": "2025-09-03"}	postgres	2025-09-20 02:23:48.074282
33	payments	INSERT	\N	{"id": 16, "amount": 500.00, "client_id": 2, "payment_date": "2025-09-09"}	postgres	2025-09-20 02:29:45.660591
34	payments	INSERT	\N	{"id": 18, "amount": 500.00, "client_id": 2, "payment_date": "2025-09-10"}	postgres	2025-09-20 02:30:28.75483
35	products	UPDATE	\N	{"id": 4, "status": "non_livree", "quantity": 1, "client_id": 3, "product_id": 1, "production_date": "2025-09-04"}	postgres	2025-09-21 00:02:22.212286
36	products	UPDATE	\N	{"id": 8, "status": "non_livree", "quantity": 2, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-21 00:02:22.212286
37	products	UPDATE	\N	{"id": 10, "status": "non_livree", "quantity": 1, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-21 00:02:22.212286
38	products	UPDATE	\N	{"id": 11, "status": "non_livree", "quantity": 1, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-21 00:02:22.212286
39	products	UPDATE	\N	{"id": 12, "status": "non_livree", "quantity": 3, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-21 00:02:22.212286
40	products	UPDATE	\N	{"id": 13, "status": "non_livree", "quantity": 1, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-21 00:02:22.212286
41	products	UPDATE	\N	{"id": 3, "status": "livree", "quantity": 10, "client_id": 2, "product_id": 3, "production_date": "2025-09-03"}	postgres	2025-09-21 00:02:22.212286
42	products	UPDATE	\N	{"id": 5, "status": "livree", "quantity": 3, "client_id": 2, "product_id": 2, "production_date": "2025-09-05"}	postgres	2025-09-21 00:02:22.212286
\.


--
-- Data for Name: clients; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.clients (client_id, phone, name) FROM stdin;
2	+21655123456	Fatima Zohra
3	+21677123456	Ahmed Trabelsi
7	29590495	Tarak Dhieb
\.


--
-- Data for Name: employees; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.employees (employee_id, phone, name, hour_price) FROM stdin;
6	29590495	Tarak Dhieb	12.00
2	25252525	Amina Cherif	13.00
9	29590496	sarrah 	1.00
\.


--
-- Data for Name: payments; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.payments (id, client_id, payment_date, amount) FROM stdin;
3	3	2025-09-07	1200.00
4	2	2025-09-08	106.50
8	2	2025-09-19	500.00
11	2	2025-09-01	5000.00
12	2	2025-09-02	500.00
13	2	2025-09-03	500.00
16	2	2025-09-09	500.00
18	2	2025-09-10	500.00
\.


--
-- Data for Name: productcatalog; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.productcatalog (product_id, name, price) FROM stdin;
1	Robe de Mariage	1200.00
3	Tissu Coton (1m)	15.75
4	Kaftan Traditionnel	450.00
5	Broderie Artisanale	80.00
9	Robe de Mariage	1000.00
2	tissu 	5000.00
\.


--
-- Data for Name: products; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.products (id, client_id, product_id, quantity, production_date, status) FROM stdin;
4	3	1	1	2025-09-04	non_livree
8	2	2	2	2025-09-05	non_livree
10	2	2	1	2025-09-05	non_livree
11	2	2	1	2025-09-05	non_livree
12	2	2	3	2025-09-05	non_livree
13	2	2	1	2025-09-05	non_livree
3	2	3	10	2025-09-03	livree
5	2	2	3	2025-09-05	livree
\.


--
-- Data for Name: workhistory; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.workhistory (id, employee_id, work_date, worked_hours) FROM stdin;
22	2	2025-09-17	8.00
23	2	2025-09-19	0.00
26	2	2025-09-20	14.00
28	6	2025-09-20	0.00
\.


--
-- Name: audit_log_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.audit_log_id_seq', 42, true);


--
-- Name: clients_client_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.clients_client_id_seq', 14, true);


--
-- Name: employees_employee_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.employees_employee_id_seq', 9, true);


--
-- Name: payments_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.payments_id_seq', 18, true);


--
-- Name: productcatalog_product_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.productcatalog_product_id_seq', 9, true);


--
-- Name: products_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.products_id_seq', 13, true);


--
-- Name: workhistory_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.workhistory_id_seq', 29, true);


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
-- Name: workhistory work_hours_validation_trigger; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER work_hours_validation_trigger BEFORE INSERT OR UPDATE ON public.workhistory FOR EACH ROW EXECUTE FUNCTION public.validate_work_hours();


--
-- Name: payments payments_client_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_client_id_fkey FOREIGN KEY (client_id) REFERENCES public.clients(client_id) ON DELETE CASCADE;


--
-- Name: products products_client_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_client_id_fkey FOREIGN KEY (client_id) REFERENCES public.clients(client_id) ON DELETE CASCADE;


--
-- Name: products products_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.productcatalog(product_id);


--
-- Name: workhistory workhistory_employee_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.workhistory
    ADD CONSTRAINT workhistory_employee_id_fkey FOREIGN KEY (employee_id) REFERENCES public.employees(employee_id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict o53iB2Rf2bgeJYvfQ0YNU6Jj3B0BTIPq4RWEP61qlNxFQxTR9Pxfp3gRAEjgezY

