import logging
import os
from platformdirs                     import user_log_dir

class Logger():

    """
    Class Docstring - Logger

    Logger configuration to track key changs and to allow troubleshooting of scenarios.


    ...

    ----------
    Attributes and Variables
    ----------
    _intance
        Tracking variable used to set the instance as a signletone class. Each time a new instance is created the value of this attribute is returned

    self.log_file
        Name and Path used by the logger to store all the logs generated during the execution.

    self.enable_console
        Control variable used to show logs in the terminal. Set to False for production versions.

    self.logger
        Logger instance.

    self.formatter
        Format defined to record the logs of the execution. Will follow the format "Date - Logger Name - Logger Level - Message".

    self.file_handler
        Logger Handler used to store the log records in the defined file.

    self.console_handler
        Logger Handler used to print the different logs within the terminal. Used for testing purposes.
    
    ----------
    Methods
    ----------
    info
        Uses the internal logger instance to generate a INFO level record.

    warning
        Uses the internal logger instance to generate a WARNING level record.

    error
        Uses the internal logger instance to generate a ERROR level record.
        
    """


    _intance                    = None

    def __new__(cls):

        if cls._intance is None:

            cls._intance        = super(Logger, cls).__new__(cls)

        return cls._intance 

    def __init__(self):

        if hasattr(self, "_initialized"):
            
            return
    
        self._initialized = True

        self.log_dir            =   f"{user_log_dir()}/xdr_kspm_installation/"

        self.check_logger_dir()

        self.log_file           =   f"{self.log_dir}/XDR_KSPM_Installation.log"

        self.enable_console     =   True

        self.logger             =   logging.getLogger("XDR & KSPM Installation")

        self.logger.setLevel("INFO")

        self.formatter          =   logging.Formatter(
            "%(asctime)s - %(name)s - %(levelname)s - %(message)s"
        )

        self.file_handler       =   logging.FileHandler(self.log_file)

        self.file_handler.setFormatter(self.formatter)

        self.logger.addHandler(self.file_handler)

        if self.enable_console:

            self.console_handler    =   logging.StreamHandler()

            self.console_handler.setFormatter(self.formatter)

            self.logger.addHandler(self.console_handler)

    def check_logger_dir(self):

        log_directory = os.path.dirname(self.log_dir)

        if log_directory and not os.path.exists(log_directory):

            os.makedirs(log_directory)

    def info(self, message):
        """
        Method Docstring - info

        Uses the internal logger instance to generate a INFO level record.

        ...

        ----------
        Parameters
        ----------
        message: str
            String used as message to create the record of the log

        ----------
        Returns
        ----------
            None

        """

        self.logger.info(message)

    def warning(self, message):
        """
        Method Docstring - info

        Uses the internal logger instance to generate a WARNING level record.

        ...

        ----------
        Parameters
        ----------
        message: str
            String used as message to create the record of the log

        ----------
        Returns
        ----------
            None

        """

        self.logger.warning(message)

    def error(self, message):
        """
        Method Docstring - info

        Uses the internal logger instance to generate a error level record.

        ...

        ----------
        Parameters
        ----------
        message: str
            String used as message to create the record of the log

        ----------
        Returns
        ----------
            None

        """

        self.logger.error(message)
